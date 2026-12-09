package com.pathclear.pathclear

import android.app.Application
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/** Keeps the Dart session alive when the activity is hidden or recreated. */
class PathClearApplication : Application() {
    lateinit var engine: FlutterEngine
    lateinit var device: DeviceBridge
    override fun onCreate() {
        super.onCreate()
        engine = FlutterEngine(this)
        device = DeviceBridge(this, engine.dartExecutor.binaryMessenger)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
    }
}
