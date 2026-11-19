
package dev.taptrack.taptrack

import android.content.Intent
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import dev.taptrack.taptrack.widget.TapTrackWidgetProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var cameraChannel: MethodChannel? = null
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
        cameraChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "dev.taptrack.taptrack/nfc"
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "waitForCameraRelease" -> waitForCameraRelease(result)
                    else -> result.notImplemented()
                }
            }
        }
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
        cameraChannel?.setMethodCallHandler(null)
        cameraChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // CameraX unbinds its use cases before Android finishes closing the camera.
    // Some devices reject NFC reader mode until camera polling restrictions clear.
    private fun waitForCameraRelease(result: MethodChannel.Result) {
        val manager = getSystemService(CameraManager::class.java)
        val cameraIds = try {
            manager?.cameraIdList.orEmpty().toSet()
        } catch (_: CameraAccessException) {
            emptySet()
        }
        if (manager == null || cameraIds.isEmpty()) {
            result.success(null)
            return
        }

        val waiting = cameraIds.toMutableSet()
        val handler = Handler(Looper.getMainLooper())
        val callback = object : CameraManager.AvailabilityCallback() {
            private var finished = false
            private val finish = Runnable {
                if (!finished) {
                    finished = true
                    handler.removeCallbacksAndMessages(null)
                    manager.unregisterAvailabilityCallback(this)
                    result.success(null)
                }
            }

            fun listen() {
                manager.registerAvailabilityCallback(this, handler)
                handler.postDelayed({ finish.run() }, 4000)
            }

            override fun onCameraAvailable(cameraId: String) {
                if (finished || !waiting.remove(cameraId) || waiting.isNotEmpty()) return
                // Let CameraService's NFC polling notification reach the NFC service.
                handler.postDelayed(finish, 100)
            }

            override fun onCameraUnavailable(cameraId: String) {
                if (finished || cameraId !in cameraIds) return
                waiting.add(cameraId)
                handler.removeCallbacks(finish)
            }
        }
        callback.listen()
    }

    private fun scanLink(intent: Intent?): String? = intent?.data
        ?.takeIf { it.scheme == "taptrack" && it.host == "scan" }
        ?.toString()
}
