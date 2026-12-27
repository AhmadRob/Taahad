package com.ahmadrob.taahad

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Shares its engine with the recitation, which goes on without the screen.
class MainActivity : AudioServiceActivity() {
    private var files: MethodChannel? = null

    /** Text of a file opened from another app, until the app asks for it. */
    private var waiting: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        fastestScreen()
        // Not again when Android only rebuilds the screen.
        if (savedInstanceState == null) receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
    }

    /** Some phones hold an app at 60 frames a second until it asks. */
    private fun fastestScreen() {
        try {
            @Suppress("DEPRECATION")
            val screen = windowManager.defaultDisplay ?: return
            val now = screen.mode
            val best = screen.supportedModes
                .filter {
                    it.physicalWidth == now.physicalWidth &&
                        it.physicalHeight == now.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            window.attributes = window.attributes.apply {
                preferredDisplayModeId = best.modeId
            }
        } catch (e: Exception) {
            Log.w("taahad", "Screen rate", e)
        }
    }

    private fun receive(intent: Intent?) {
        val uri: Uri = when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND ->
                if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            else -> null
        } ?: return
        if (uri.scheme != "content") return
        Thread {
            // Anything larger than this is not a Taahad file.
            val limit = 8 * 1024 * 1024
            val text = try {
                contentResolver.openInputStream(uri)?.use { s ->
                    val out = java.io.ByteArrayOutputStream()
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = s.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        if (out.size() > limit) return@use ""
                    }
                    out.toString("UTF-8")
                }
            } catch (e: Exception) {
                Log.w("taahad", "Could not read the file", e)
                ""
            } ?: ""
            runOnUiThread {
                waiting = text
                files?.invokeMethod("arrived", null)
            }
        }.start()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "taahad/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    TaahadWidget.updateAll(applicationContext)
                    result.success(null)
                } else if (call.method == "notificationSettings") {
                    startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    )
                    result.success(null)
                } else if (!WidgetShelf.handle(this, call, result)) {
                    result.notImplemented()
                }
            }
        DownloadService.channel = MethodChannel(messenger, "taahad/download").also {
            it.setMethodCallHandler { call, result ->
                DownloadService.handle(applicationContext, call, result)
            }
        }
        files = MethodChannel(messenger, "taahad/files").also {
            it.setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(waiting)
                    waiting = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }
}
