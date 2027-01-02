package dev.oazzies.mangabaka_app.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import dev.oazzies.mangabaka_app.R
import java.util.concurrent.Executors

/** Draws one state of the widget, in the colours the app has now. */
@Suppress("DEPRECATION") // Before Android 12 a list can only ask a service for its rows.
internal class WidgetViews private constructor(private val context: Context, store: WidgetStore, val snapshot: Snapshot) {
    private val taps = store.taps
    val rows = store.rowsOf(snapshot)

    fun widget(isNarrow: Boolean): RemoteViews = when {
        !snapshot.hasRows -> message()
        // The rows can be gone already: the app may publish while this draws.
        isNarrow && rows.isNotEmpty() -> single(rows.first())
        else -> views(R.layout.widget_list).apply {
            tint(R.id.surface) { it.surface }
            // A newer launcher that asks the service shows old covers next to new titles.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setRemoteAdapter(R.id.rows, items())
            } else {
                setRemoteAdapter(R.id.rows, Intent(context, WidgetRows::class.java))
            }
            setPendingIntentTemplate(R.id.rows, WidgetAction.template(context))
        }
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun items() = RemoteViews.RemoteCollectionItems.Builder()
        .setHasStableIds(true)
        .apply { rows.forEach { addItem(it.stableId, row(it)) } }
        .build()

    private fun message() = views(R.layout.widget_message).apply {
        tint(R.id.surface) { it.surface }
        show(R.id.message, snapshot.message.isNotEmpty())
        setTextViewText(R.id.message, snapshot.message)
        color(R.id.message, "setTextColor") { it.text }
        tint(R.id.open_back) { it.accent }
        setTextViewText(R.id.open_text, snapshot.button)
        color(R.id.open_text, "setTextColor") { it.onAccent }
        setOnClickPendingIntent(R.id.open, WidgetAction.OPEN.pending(context))
    }

    private fun single(row: Row) = views(R.layout.widget_single).apply {
        tint(R.id.surface) { it.surface }
        fill(row, coverWidth = 72) { id, action ->
            setOnClickPendingIntent(id, action.pending(context, row.id))
        }
        setContentDescription(R.id.series, "${row.title}, ${progressOf(row)}")
    }

    fun row(row: Row) = views(R.layout.widget_row).apply {
        setTextViewText(R.id.title, row.title)
        color(R.id.title, "setTextColor") { it.text }
        fill(row, coverWidth = 40) { id, action ->
            setOnClickFillInIntent(id, action.fillIn(row.id))
        }
    }

    private fun RemoteViews.fill(row: Row, coverWidth: Int, onClick: (id: Int, action: WidgetAction) -> Unit) {
        val cover = WidgetCovers.read(context, row, coverWidth)
        if (cover != null) {
            setImageViewBitmap(R.id.cover, cover)
            setInt(R.id.cover, "setColorFilter", 0)
        } else {
            setImageViewResource(R.id.cover, R.drawable.widget_cover)
            tint(R.id.cover) { it.cover }
        }
        setTextViewText(R.id.progress, progressOf(row))
        color(R.id.progress, "setTextColor") { it.muted }

        val canAdd = taps.canAdd(row)
        val isFinished = !canAdd && row.asksAtLast
        show(R.id.undo, taps.canUndo(row))
        show(R.id.finish, isFinished)
        // Keeps its place, so that the undo next to it does not move under the finger.
        setViewVisibility(
            R.id.add,
            if (canAdd) View.VISIBLE else if (isFinished) View.GONE else View.INVISIBLE,
        )
        tint(R.id.add_back) { it.accent }
        color(R.id.add_text, "setTextColor") { it.onAccent }
        for (id in intArrayOf(R.id.undo_back, R.id.finish_back)) tint(id) { it.outline }
        for (id in intArrayOf(R.id.undo_icon, R.id.finish_icon)) tint(id) { it.text }

        setContentDescription(R.id.add, snapshot.addLabel.replace("{title}", row.title))
        setContentDescription(R.id.undo, snapshot.undoLabel.replace("{title}", row.title))
        setContentDescription(R.id.finish, snapshot.finishLabel.replace("{title}", row.title))
        onClick(R.id.series, WidgetAction.OPEN)
        onClick(R.id.add, WidgetAction.ADD)
        onClick(R.id.undo, WidgetAction.UNDO)
        onClick(R.id.finish, WidgetAction.FINISH)
    }

    private fun progressOf(row: Row) = row.progress.replace("{value}", "${taps.valueOf(row)}")

    private fun views(layout: Int) = RemoteViews(context.packageName, layout)

    private fun RemoteViews.show(id: Int, isShown: Boolean) =
        setViewVisibility(id, if (isShown) View.VISIBLE else View.GONE)

    private fun RemoteViews.tint(id: Int, pick: (Palette) -> Int) = color(id, "setColorFilter", pick)

    private fun RemoteViews.color(id: Int, method: String, pick: (Palette) -> Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setColorInt(id, method, pick(snapshot.light), pick(snapshot.dark))
            return
        }
        val night = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        setInt(id, method, pick(if (night == Configuration.UI_MODE_NIGHT_YES) snapshot.dark else snapshot.light))
    }

    companion object {
        /** Under this there is no room for a title next to the cover and the +1. */
        private const val LIST_WIDTH_DP = 200

        /** Null before the app published anything. */
        fun read(context: Context): WidgetViews? {
            val store = WidgetStore(context)
            return store.snapshot?.let { WidgetViews(context, store, it) }
        }

        fun idsOf(context: Context): IntArray = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, ReadingWidget::class.java))

        private val drawing = Executors.newSingleThreadExecutor()

        /** Not on the main thread, because it reads covers, and in turns, so that the last state stays. */
        fun draw(context: Context, onDone: () -> Unit = {}) = drawing.execute {
            drawNow(context)
            onDone()
        }

        private fun loading(context: Context) =
            RemoteViews(context.packageName, R.layout.widget_loading).apply {
                setOnClickPendingIntent(android.R.id.background, WidgetAction.OPEN.pending(context))
            }

        private fun drawNow(context: Context) {
            val ids = idsOf(context)
            if (ids.isEmpty()) return
            val views = read(context)
            val manager = AppWidgetManager.getInstance(context)
            for (id in ids) {
                val width = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                val isNarrow = width in 1 until LIST_WIDTH_DP
                manager.updateAppWidget(id, views?.widget(isNarrow) ?: loading(context))
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                manager.notifyAppWidgetViewDataChanged(ids, R.id.rows)
            }
        }
    }
}
