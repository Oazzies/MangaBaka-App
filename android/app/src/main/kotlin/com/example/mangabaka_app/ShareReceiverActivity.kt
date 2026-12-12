package dev.oazzies.mangabaka_app

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Owns the ACTION_SEND filter so a share never starts a second MainActivity, and with it a
 * second Flutter engine, inside the sending app's task.
 */
class ShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = sharedText(intent)
        if (text != null) {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .setAction(MainActivity.ACTION_SHARED_TEXT)
                    .putExtra(Intent.EXTRA_TEXT, text)
                    // Reuses the running MainActivity through onNewIntent, or starts the app.
                    .addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                    )
            )
        }
        finish()
    }

    private fun sharedText(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("text/") != true) return null
        return intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
            ?.toString()
            ?.take(MainActivity.MAX_SHARE_LENGTH)
    }
}
