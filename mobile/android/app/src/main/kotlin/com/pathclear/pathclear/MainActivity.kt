package com.pathclear.pathclear

import io.flutter.embedding.android.FlutterActivity
import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var glassesNetwork: GlassesNetwork? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
    override fun onDestroy() {
        glassesNetwork?.dispose()
        glassesNetwork = null
        if ((application as PathClearApplication).device.activity === this) (application as PathClearApplication).device.activity = null
        super.onDestroy()
    }
}
