package com.pathclear.pathclear

import android.content.*
import android.app.Activity
import android.content.pm.PackageManager
import android.Manifest
import android.media.*
import android.os.*
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.accessibility.AccessibilityManager
import io.flutter.plugin.common.*
import java.io.File

/** Synthesizes locally, then plays through an explicitly selected output. */
class DeviceBridge(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    var activity: Activity? = null
    private var pendingSession: MethodChannel.Result? = null
    private val handler = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val accessibility = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
    private var sink: EventChannel.EventSink? = null
    private var phoneTest = false // Deliberately never persisted.
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var player: MediaPlayer? = null
    private var pending: MethodChannel.Result? = null
    private var generation = 0
    private var speechFile: File? = null
    private var selectedId: Int? = null
    private var focus: AudioFocusRequest? = null
    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) handler.post { failSpeech("Audio interrupted by another app. Repeat when ready.") }
    }
    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(devices: Array<out AudioDeviceInfo>) { emitStatus() }
        override fun onAudioDevicesRemoved(devices: Array<out AudioDeviceInfo>) {
            if (devices.any { it.id == selectedId }) failSpeech("Audio disconnected. Check the temple speaker.")
            emitStatus()
        }
    }
    init {
        MethodChannel(messenger, "pathclear/device").setMethodCallHandler(this)
        EventChannel(messenger, "pathclear/device_events").setStreamHandler(this)
        audio.registerAudioDeviceCallback(deviceCallback, handler)
        accessibility.addTouchExplorationStateChangeListener { emitStatus() }
    }
    private fun isBluetooth(device: AudioDeviceInfo): Boolean = device.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
        device.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
        (Build.VERSION.SDK_INT >= 31 && (device.type == AudioDeviceInfo.TYPE_BLE_HEADSET || device.type == AudioDeviceInfo.TYPE_BLE_SPEAKER))
    private fun output(): AudioDeviceInfo? {
        val outputs = audio.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        return if (phoneTest) outputs.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
        else outputs.firstOrNull { it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP }
            ?: outputs.firstOrNull { isBluetooth(it) }
    }
    private fun status(): Map<String, Any> {
        val out = output()
        return mapOf("available" to (out != null), "outputId" to (out?.id?.toString() ?: ""),
            "sessionActive" to (SessionService.active != null),
            "notificationsAllowed" to (Build.VERSION.SDK_INT < 33 || context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED),
            "outputName" to (if (phoneTest) "Phone speaker · testing only" else out?.productName?.toString() ?: "No Bluetooth audio detected"),
            "phoneTestOutput" to phoneTest,
            "bluetoothMic" to audio.getDevices(AudioManager.GET_DEVICES_INPUTS).any { isBluetooth(it) },
            "talkBack" to accessibility.isTouchExplorationEnabled)
    }
    fun emitStatus() { handler.post { sink?.success(status()) } }
    fun event(action: String) { handler.post { sink?.success(mapOf("action" to action)) } }
    override fun onListen(arguments: Any?, events: EventChannel.EventSink) { sink = events; emitStatus() }
    override fun onCancel(arguments: Any?) { sink = null }
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(status())
                "bluetoothSettings" -> { context.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); result.success(null) }
                "phoneTestOutput" -> { stopSpeech(); phoneTest = call.arguments == true; emitStatus(); result.success(null) }
                "startSession" -> {
                    if (output() == null) throw IllegalStateException("Connect and check the temple speaker first.")
                    if (pendingSession != null) throw IllegalStateException("A session is already starting.")
                    if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        val host = activity ?: throw IllegalStateException("Open PathClear to enable session controls.")
                        pendingSession = result
                        host.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 6402)
                    } else launchSession(result)
                }
                "heartbeat" -> {
                    val service = SessionService.active ?: throw IllegalStateException("The Android session has stopped.")
                    service.heartbeat(); result.success(null)
                }
                "stopSession" -> {
                    pendingSession?.error("session_canceled", "Session start canceled.", null); pendingSession = null
                    context.stopService(Intent(context, SessionService::class.java)); result.success(null)
                }
                "speak" -> speak(call.argument<String>("text") ?: "", call.argument<Double>("rate") ?: .45, call.argument<String>("language") == "fil", result)
                "stopSpeech" -> { stopSpeech(); result.success(null) }
                else -> result.notImplemented()
            }
        } catch (failure: Exception) { result.error("device_error", failure.message, null) }
    }
    private fun launchSession(result: MethodChannel.Result) {
        try {
            val intent = Intent(context, SessionService::class.java)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent) else context.startService(intent)
            result.success(null)
        } catch (failure: Exception) { result.error("session_failed", failure.message, null) }
    }
    fun notificationPermissionResult() {
        val result = pendingSession ?: return
        pendingSession = null
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED)
            result.error("notification_permission", "Allow PathClear notifications to access Pause, Repeat and Mute while the phone is pocketed.", null)
        else launchSession(result)
    }
    private fun attributes() = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
    private fun speak(text: String, rate: Double, filipino: Boolean, result: MethodChannel.Result) {
        stopSpeech()
        if (output() == null) { result.error("audio_disconnected", "Connect Bluetooth audio or enable phone audio testing in Diagnostics.", null); return }
        if (audio.getStreamVolume(AudioManager.STREAM_MUSIC) == 0) { result.error("audio_muted", "Media volume is zero. Increase the device media volume and retry.", null); return }
        pending = result
        val token = generation
        handler.postDelayed({ if (token == generation && pending != null) failSpeech("Speech timed out. Check the Android offline voice and audio output.") }, 30_000)
        if (ttsReady) synthesize(text, rate, token, filipino)
        else {
            tts?.shutdown()
            tts = TextToSpeech(context) { status -> handler.post {
                ttsReady = status == TextToSpeech.SUCCESS
                if (token == generation) {
                    if (ttsReady) synthesize(text, rate, token, filipino) else failSpeech("Android text-to-speech is unavailable.")
                }
            } }
        }
    }
    private fun synthesize(text: String, rate: Double, token: Int, filipino: Boolean) {
        if (token != generation) return
        val engine = tts ?: return
        val languages = if (filipino) setOf("fil", "tl") else setOf("en")
        val localVoice = engine.voices?.filter { !it.isNetworkConnectionRequired && it.locale.language in languages }
            ?.maxByOrNull { if (it.locale.country == (if (filipino) "PH" else "US")) 1 else 0 }
        if (localVoice == null || engine.setVoice(localVoice) != TextToSpeech.SUCCESS) {
            failSpeech("Install an offline voice for the selected language and retry.")
            return
        }
        engine.setSpeechRate((rate * 2).toFloat().coerceIn(.5f, 1.5f))
        val file = File(context.cacheDir, "pathclear-speech-$token.wav")
        speechFile = file
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) {}
            override fun onDone(id: String?) { handler.post { if (token == generation) play(file, token) } }
            @Deprecated("Android legacy callback")
            override fun onError(id: String?) { handler.post { if (token == generation) failSpeech("Speech synthesis failed.") } }
        })
        if (engine.synthesizeToFile(text, Bundle(), file, token.toString()) != TextToSpeech.SUCCESS) failSpeech("Could not prepare speech.")
    }
    private fun play(file: File, token: Int) {
        val target = output() ?: run { failSpeech("Audio disconnected before playback."); return }
        selectedId = target.id
        val granted = if (Build.VERSION.SDK_INT >= 26) {
            focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).setAudioAttributes(attributes()).setOnAudioFocusChangeListener(focusListener).build()
            audio.requestAudioFocus(focus!!)
        } else audio.requestAudioFocus(focusListener, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        if (granted != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) { failSpeech("Audio is busy. Repeat when other audio has finished."); return }
        try {
            val media = MediaPlayer()
            player = media
            media.setAudioAttributes(attributes())
            media.setDataSource(file.absolutePath)
            if (!media.setPreferredDevice(target)) { failSpeech("Android could not select the intended audio output."); return }
            media.setVolume(0f, 0f)
            var verified = false
            media.addOnRoutingChangedListener({ routing ->
                if (token == generation && verified && routing.routedDevice?.id != target.id) failSpeech("Audio route changed. Check the speaker and repeat.")
            }, handler)
            media.setOnErrorListener { _, _, _ -> if (token == generation) failSpeech("Audio playback failed."); true }
            media.setOnCompletionListener { if (token == generation) {
                if (verified) completeSpeech() else failSpeech("Audio route was not verified. Retry the audio check.")
            } }
            media.setOnPreparedListener {
                if (token != generation) return@setOnPreparedListener
                media.start() // Muted until Android confirms the actual route.
                val deadline = SystemClock.elapsedRealtime() + 2_000
                fun verifyRoute() {
                    if (token != generation) return
                    if (media.routedDevice?.id == target.id) {
                        verified = true
                        media.pause()
                        media.setOnSeekCompleteListener { if (token == generation) { media.setVolume(1f, 1f); media.start() } }
                        media.seekTo(0)
                    } else if (SystemClock.elapsedRealtime() >= deadline) failSpeech("Could not verify the intended audio route. No speech was played.")
                    else handler.postDelayed({ verifyRoute() }, 20)
                }
                verifyRoute()
            }
            media.prepareAsync()
        } catch (failure: Exception) { failSpeech("Audio playback failed: ${failure.message}") }
    }
    private fun releasePlayback() {
        player?.release(); player = null; selectedId = null
        if (Build.VERSION.SDK_INT >= 26) focus?.let { audio.abandonAudioFocusRequest(it) }
        else audio.abandonAudioFocus(focusListener)
        focus = null
        speechFile?.delete(); speechFile = null
    }
    private fun completeSpeech() {
        val result = pending; pending = null; generation++
        releasePlayback(); result?.success(null)
    }
    private fun failSpeech(message: String) {
        val result = pending; pending = null; generation++
        tts?.stop(); releasePlayback()
        result?.error("speech_failed", message, null)
    }
    fun stopSpeech() {
        val result = pending; pending = null; generation++
        tts?.stop(); releasePlayback()
        result?.error("speech_canceled", "Speech stopped.", null)
    }
}
