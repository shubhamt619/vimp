package io.github.shubhamt619.vimp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EngineHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, VideoEngine())
    }
}
