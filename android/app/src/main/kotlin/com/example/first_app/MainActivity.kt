package com.example.first_app

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val requestExport = 4731
    private var pending: Pair<String, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yumehub/library")
            .setMethodCallHandler { call, result ->
                when {
                    call.method != "export" -> result.notImplemented()
                    pending != null -> result.error("busy", "Export in progress", null)
                    call.arguments !is String -> result.error("invalid", "Missing library", null)
                    else -> {
                        pending = Pair(call.arguments as String, result)
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, "YumeHub-library.json")
                        }
                        try {
                            startActivityForResult(intent, requestExport)
                        } catch (_: Exception) {
                            pending = null
                            result.error("picker", "Document picker unavailable", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != requestExport) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (json, result) = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || uri.scheme != "content") {
            result.success(false)
            return
        }
        Thread {
            val success = try {
                val stream = requireNotNull(contentResolver.openOutputStream(uri, "wt"))
                stream.bufferedWriter(Charsets.UTF_8).use { it.write(json) }
                true
            } catch (_: Exception) {
                false
            }
            runOnUiThread {
                if (success) result.success(true)
                else result.error("write", "Could not write library", null)
            }
        }.start()
    }
}
