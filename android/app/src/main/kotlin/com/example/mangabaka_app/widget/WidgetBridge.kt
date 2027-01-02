package dev.oazzies.mangabaka_app.widget

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/**
 * Connects the widget with the Dart code, `home_widget_channel.dart`: that of the app while it
 * runs, or else of an engine of its own. Never both at once, because two that renew the sign-in
 * at the same moment sign the user out. Main thread only.
 */
internal class WidgetBridge private constructor(private val context: Context) {
    private class Host(val engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        var isReady = false
        var isStopping = false
    }

    /** A late answer to one that was given up says nothing about the next. */
    private class Save(val host: Host)

    private val handler = Handler(Looper.getMainLooper())
    private val store = WidgetStore(context)

    /** More than one when another app opened a link in a task of its own. */
    private val apps = mutableListOf<Host>()
    private val app get() = apps.lastOrNull()
    private var background: Host? = null

    private var saving: Save? = null
    /** When the undo of the last tap is over, in the time of [handler]. */
    private var saveAt = 0L
    private var waiting = emptyList<(isDone: Boolean) -> Unit>()
    private var onStopped = emptyList<() -> Unit>()
    private var target: Map<String, Any?>? = null

    private val next = Runnable { proceed() }
    private val giveUp = Runnable {
        Log.w(TAG, "Saving took too long")
        val save = saving
        if (save != null) {
            finish(save, isSaved = false)
        } else {
            answer(false)
            stopBackground {}
        }
    }

    fun connect(engine: FlutterEngine) {
        listen(Host(engine))
    }

    /** The app closes, and its engine goes with it. */
    fun disconnect(engine: FlutterEngine) {
        val host = apps.find { it.engine === engine } ?: return
        apps.remove(host)
        if (apps.isEmpty()) target = null
        saving?.takeIf { it.host === host }?.let { finish(it, isSaved = false) }
        handler.post(::proceed)
    }

    private fun listen(host: Host) = host.channel.setMethodCallHandler { call, result ->
        when (call.method) {
            "attach" -> {
                host.isReady = false
                apps.remove(host)
                apps.add(host)
                stopBackground { result.success(null) }
            }
            "ready" -> {
                host.isReady = true
                val isApp = host in apps
                result.success(mapOf("isPlaced" to isPlaced, "target" to target.takeIf { isApp }))
                if (isApp) {
                    target = null
                    flush()
                }
                proceed()
            }
            "publish" -> {
                if (isPlaced) {
                    store.publish(call.arguments as String)
                    WidgetViews.draw(context)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private val isPlaced get() = WidgetViews.idsOf(context).isNotEmpty()

    fun placed(isPlaced: Boolean) {
        apps.filter { it.isReady }.forEach { it.channel.invokeMethod("placed", isPlaced) }
    }

    /** Opens a series in the app of [engine], or in the one that is starting, as soon as it can. */
    fun open(target: Map<String, Any?>, engine: FlutterEngine?) {
        val host = apps.find { it.engine === engine && it.isReady }
        if (host == null) this.target = target else host.channel.invokeMethod("open", target)
    }

    fun tapped() {
        saveAt = SystemClock.uptimeMillis() + WidgetJob.TAP_DELAY_MILLIS
        if (!WidgetJob.isRunning) WidgetJob.schedule(context)
    }

    /** Saves right away when the app comes up, so that it shows what the widget shows. */
    fun flush() {
        if (app?.isReady != true || store.taps.all.isEmpty()) return
        saveAt = 0
        sync {}
    }

    fun sync(onDone: (isDone: Boolean) -> Unit) {
        waiting += onDone
        proceed()
    }

    /** Android stops the job of [onDone], and starts it again later. */
    fun stopped(onDone: (isDone: Boolean) -> Unit) {
        waiting -= onDone
        if (waiting.isEmpty() && saving == null) stopBackground {}
    }

    private fun proceed() {
        if (waiting.isEmpty() || saving != null) return
        handler.removeCallbacks(next)
        handler.removeCallbacks(giveUp)
        if (store.taps.all.isEmpty() && (store.snapshot != null || !isPlaced)) {
            answer(true)
            return stopBackground {}
        }
        if (SystemClock.uptimeMillis() < saveAt) {
            handler.postAtTime(next, saveAt)
            return
        }
        handler.postDelayed(giveUp, SYNC_LIMIT_MILLIS)
        val host = app ?: background ?: startBackground()
        if (host.isReady && !host.isStopping) save(host)
    }

    private fun save(host: Host) {
        val save = Save(host)
        saving = save
        store.taps = store.taps.startSaving()
        WidgetViews.draw(context)
        val taps = store.taps.all.map {
            mapOf("id" to it.id, "account" to it.account, "isVolume" to it.isVolume, "value" to it.to)
        }
        host.channel.invokeMethod("sync", taps, Answer { isSaved -> finish(save, isSaved) })
    }

    private fun finish(save: Save, isSaved: Boolean) {
        if (saving !== save) return
        saving = null
        if (isSaved) {
            store.taps = store.taps.endSaving()
            WidgetViews.draw(context)
        }
        // What was tapped in the meantime is saved in the same run.
        if (isSaved && waiting.isNotEmpty() && store.taps.all.isNotEmpty()) return proceed()
        answer(isSaved)
        if (save.host === background) stopBackground {}
    }

    private fun answer(isDone: Boolean) {
        handler.removeCallbacks(giveUp)
        val all = waiting
        waiting = emptyList()
        all.forEach { it(isDone) }
    }

    private fun startBackground(): Host {
        val host = Host(FlutterEngine(context))
        background = host
        listen(host)
        val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
        host.engine.dartExecutor.executeDartEntrypoint(DartEntrypoint(bundle, "homeWidgetMain"))
        return host
    }

    /** Lets it finish what may not be cut off, such as renewing the sign-in. */
    private fun stopBackground(onDone: () -> Unit) {
        val host = background ?: return onDone()
        onStopped += onDone
        if (host.isStopping) return
        host.isStopping = true
        // It only reads before it is ready.
        if (!host.isReady) return destroy(host)
        handler.postDelayed({ destroy(host) }, STOP_LIMIT_MILLIS)
        // Posted, because this runs inside a message of the engine.
        host.channel.invokeMethod("stop", null, Answer { handler.post { destroy(host) } })
    }

    private fun destroy(host: Host) {
        if (background !== host) return
        background = null
        // What it was not done with goes to the app, or else to the next run.
        if (saving?.host === host) saving = null
        host.engine.destroy()
        val all = onStopped
        onStopped = emptyList()
        all.forEach { it() }
        proceed()
    }

    private class Answer(private val onAnswer: (isDone: Boolean) -> Unit) : MethodChannel.Result {
        override fun success(result: Any?) = onAnswer(true)

        override fun error(code: String, message: String?, details: Any?) {
            Log.w(TAG, "The app answered with an error: $code")
            onAnswer(false)
        }

        override fun notImplemented() = onAnswer(false)
    }

    companion object {
        private const val TAG = "ReadingWidget"
        private const val CHANNEL = "dev.oazzies.mangabaka/home_widget"
        private const val SYNC_LIMIT_MILLIS = 120_000L
        private const val STOP_LIMIT_MILLIS = 30_000L

        private var instance: WidgetBridge? = null

        fun of(context: Context): WidgetBridge =
            instance ?: WidgetBridge(context.applicationContext).also { instance = it }
    }
}
