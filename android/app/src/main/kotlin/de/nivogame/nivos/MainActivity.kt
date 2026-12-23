package de.nivogame.nivos

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Hands texts shared by other apps (YouTube links for the cinema) to `lib/kern/geteilt.dart`. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pending: Map<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Reopening from the list of recent apps repeats the old intent.
        val reopened = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        pending = if (reopened) null else shared(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nivos/teilen").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "abholen") {
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        shared(intent)?.let { channel?.invokeMethod("geteilt", it) }
    }

    private fun shared(intent: Intent?): Map<String, String>? {
        if (intent?.action != Intent.ACTION_SEND || intent.type != "text/plain") return null
        val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return null
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: ""
        return mapOf("text" to text.take(2000), "betreff" to subject.take(300))
    }
}
