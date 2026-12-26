package com.pathclear.pathclear

import io.flutter.embedding.android.FlutterActivity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var tools: MethodChannel? = null
    private var export: Pair<String, MethodChannel.Result>? = null
    private val reportRequest = 6404

    private var glassesNetwork: GlassesNetwork? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        tools = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pathclear/tools").also { channel ->
            channel.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "saveCsv" -> {
                            if (export != null) {
                                result.error("busy", "A save is already open.", null)
                            } else {
                                export = Pair(call.arguments as String, result)
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "text/csv"
                                    putExtra(Intent.EXTRA_TITLE, "PathClear-${System.currentTimeMillis()}.csv")
                                }
                                startActivityForResult(intent, reportRequest)
                            }
                        }
                        "permissions", "wifi", "bluetooth" -> {
                            val intent = when (call.method) {
                                "wifi" -> Intent(Settings.ACTION_WIFI_SETTINGS)
                                "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                                else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            }
                            startActivity(intent)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    if (call.method == "saveCsv") export = null
                    result.error("unavailable", "Unable to open Android action.", null)
                }
            }
        }
        glassesNetwork = GlassesNetwork(this, flutterEngine.dartExecutor.binaryMessenger)
    }
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        (application as PathClearApplication).engine
    override fun shouldDestroyEngineWithHost(): Boolean = false
    override fun onResume() {
        super.onResume()
        (application as PathClearApplication).device.activity = this
        (application as PathClearApplication).device.emitStatus()
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 6402) (application as PathClearApplication).device.notificationPermissionResult()
        if (requestCode == 6403) glassesNetwork?.permissionResult()
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != reportRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (csv, result) = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        Thread {
            try {
                requireNotNull(contentResolver.openOutputStream(uri)).bufferedWriter().use { it.write(csv) }
                runOnUiThread { result.success(true) }
            } catch (_: Exception) {
                runOnUiThread { result.error("save_failed", "Could not write the report.", null) }
            }
        }.start()
    }

    override fun onDestroy() {
        tools?.setMethodCallHandler(null)
        export?.second?.success(false)
        export = null
        glassesNetwork?.dispose()
        glassesNetwork = null
        if ((application as PathClearApplication).device.activity === this) (application as PathClearApplication).device.activity = null
        super.onDestroy()
    }
}
