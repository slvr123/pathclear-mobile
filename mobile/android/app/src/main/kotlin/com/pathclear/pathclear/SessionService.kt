package com.pathclear.pathclear

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.*

/** Explicit, non-restarting connection session. No microphone is kept open. */
class SessionService : Service() {
    companion object { var active: SessionService? = null; private set }
    private val handler = Handler(Looper.getMainLooper())
    private var wake: PowerManager.WakeLock? = null
    private var lastHeartbeat = 0L
    private val watchdog = object : Runnable {
        override fun run() {
            if (SystemClock.elapsedRealtime() - lastHeartbeat > 30_000) {
                bridge().event("interrupted")
                stopSelf()
            } else handler.postDelayed(this, 5_000)
        }
    }
    private fun bridge() = (application as PathClearApplication).device
    override fun onBind(intent: Intent?) = null
    override fun onCreate() {
        super.onCreate()
        active = this
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel("pathclear_session", "Eyewear session", NotificationManager.IMPORTANCE_LOW)
            )
        }
    }
    fun heartbeat() {
        lastHeartbeat = SystemClock.elapsedRealtime()
        if (wake?.isHeld == true) wake?.release()
        wake?.acquire(35_000)
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            "pause" -> { bridge().event("pause"); stopSelf(); return START_NOT_STICKY }
            "repeat" -> { bridge().event("repeat"); return START_NOT_STICKY }
            "mute" -> { bridge().stopSpeech(); bridge().event("mute"); return START_NOT_STICKY }
        }
        lastHeartbeat = SystemClock.elapsedRealtime()
        val open = PendingIntent.getActivity(this, 1, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "pathclear_session") else Notification.Builder(this)
        builder.setSmallIcon(R.drawable.ic_pathclear).setContentTitle("PathClear analysis running")
            .setContentText("Eyewear camera active. Tap to open controls.")
            .setContentIntent(open).setOngoing(true).setOnlyAlertOnce(true)
        listOf("pause" to "Pause", "repeat" to "Repeat", "mute" to "Mute").forEachIndexed { index, action ->
            val pending = PendingIntent.getService(this, 10 + index, Intent(this, SessionService::class.java).setAction(action.first), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            builder.addAction(Notification.Action.Builder(null, action.second, pending).build())
        }
        if (Build.VERSION.SDK_INT >= 29) startForeground(36, builder.build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        else startForeground(36, builder.build())
        if (wake == null) {
            wake = (getSystemService(POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "PathClear:EyewearSession").apply { acquire(35_000) }
            handler.postDelayed(watchdog, 5_000)
        } else { if (wake?.isHeld == true) wake?.release(); wake?.acquire(35_000) }
        return START_NOT_STICKY
    }
    override fun onTaskRemoved(rootIntent: Intent?) {
        bridge().event("pause")
        stopSelf()
    }
    override fun onDestroy() {
        active = null
        handler.removeCallbacksAndMessages(null)
        if (wake?.isHeld == true) wake?.release()
        wake = null
        bridge().stopSpeech()
        bridge().event("serviceStopped")
        super.onDestroy()
    }
}
