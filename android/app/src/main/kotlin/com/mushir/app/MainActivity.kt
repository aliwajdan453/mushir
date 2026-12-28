package com.mushir.app

import android.app.ActivityManager
import android.content.Context
import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mushir.app/device")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "totalRam" -> {
                            val info = ActivityManager.MemoryInfo()
                            val manager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                            manager.getMemoryInfo(info)
                            result.success(info.totalMem)
                        }
                        "freeStorage" -> result.success(StatFs(filesDir.path).availableBytes)
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("device_info_failed", e.message, null)
                }
            }
    }
}
