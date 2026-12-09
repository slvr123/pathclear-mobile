package com.pathclear.pathclear

import io.flutter.embedding.android.FlutterActivity
import android.content.Context
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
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
    }
    override fun onDestroy() {
        if ((application as PathClearApplication).device.activity === this) (application as PathClearApplication).device.activity = null
        super.onDestroy()
    }
}
