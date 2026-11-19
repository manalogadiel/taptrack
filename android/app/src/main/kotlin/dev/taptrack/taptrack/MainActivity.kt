
package dev.taptrack.taptrack

import android.content.Intent
import android.os.Bundle
import dev.taptrack.taptrack.widget.TapTrackWidgetProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingLink = scanLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = scanLink(intent) ?: return
        pendingLink = link
        channel?.invokeMethod("scanLinkAvailable", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.taptrack.taptrack/schedule_widget")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeScanLink" -> {
                    result.success(pendingLink)
                    pendingLink = null
                    if (scanLink(intent) != null) setIntent(Intent(intent).setData(null))
                }
                "publish" -> {
                    val snapshot = call.arguments as? String
                    if (snapshot == null) {
                        result.error("invalid_snapshot", "Expected a schedule snapshot", null)
                    } else {
                        TapTrackWidgetProvider.publish(this, snapshot)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun scanLink(intent: Intent?): String? = intent?.data
        ?.takeIf { it.scheme == "taptrack" && it.host == "scan" }
        ?.toString()
}
