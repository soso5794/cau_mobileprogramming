package com.example.exercise_assist

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var runningBridge: RunningBridge? = null
    private var facingBridge: FacingDirectionBridge? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        runningBridge = RunningBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        facingBridge = FacingDirectionBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }
    override fun onDestroy() {
        runningBridge?.close()
        facingBridge?.close()
        super.onDestroy()
    }
}
