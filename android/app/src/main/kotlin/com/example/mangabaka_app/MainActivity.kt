package dev.oazzies.mangabaka_app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Forwards text from ShareReceiverActivity to Dart: app_links reads only VIEW intents. */
class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var pendingShare: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity already delivered the share it was launched with.
        if (savedInstanceState == null) pendingShare = sharedText(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
            .apply {
                setMethodCallHandler { call, result ->
                    if (call.method == "takeInitialShare") {
                        result.success(pendingShare)
                        pendingShare = null
                    } else {
                        result.notImplemented()
                    }
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val text = sharedText(intent) ?: return
        val channel = shareChannel
        if (channel == null) {
            pendingShare = text
            return
        }
        // Dart may not be listening yet; it takes the pending share when it starts.
        channel.invokeMethod("share", text, object : MethodChannel.Result {
            override fun success(result: Any?) {}
            override fun error(code: String, message: String?, details: Any?) {
                pendingShare = text
            }
            override fun notImplemented() {
                pendingShare = text
            }
        })
    }

    private fun sharedText(intent: Intent?): String? {
        if (intent == null || intent.action != ACTION_SHARED_TEXT) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.take(MAX_SHARE_LENGTH)
    }

    companion object {
        const val ACTION_SHARED_TEXT = "dev.oazzies.mangabaka_app.SHARED_TEXT"
        const val MAX_SHARE_LENGTH = 8192
        private const val SHARE_CHANNEL = "dev.oazzies.mangabaka/share"
    }
}
