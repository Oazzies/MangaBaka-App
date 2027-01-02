package dev.oazzies.mangabaka_app.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import dev.oazzies.mangabaka_app.MainActivity

/** The widget with the series being read. Renaming this class takes it off every home screen. */
class ReadingWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = WidgetAction.of(intent) ?: return super.onReceive(context, intent)
        val id = intent.getStringExtra(WidgetAction.ID)
        when (action) {
            WidgetAction.OPEN -> context.startActivity(MainActivity.fromWidget(context, id, isFinished = false))
            WidgetAction.FINISH -> context.startActivity(MainActivity.fromWidget(context, id, isFinished = true))
            WidgetAction.ADD -> change(context, id) { row, account -> add(row, account) }
            WidgetAction.UNDO -> change(context, id) { row, _ -> undo(row) }
        }
    }

    private fun change(context: Context, id: String?, change: Taps.(row: Row, account: String?) -> Taps) {
        val store = WidgetStore(context)
        val snapshot = store.snapshot ?: return
        val row = snapshot.rows.find { it.id == id } ?: return
        val before = store.taps
        val after = before.change(row, snapshot.account)
        if (after == before) return
        store.taps = after
        draw(context)
        WidgetBridge.of(context).tapped()
    }

    private fun draw(context: Context) {
        val broadcast = goAsync()
        WidgetViews.draw(context) { broadcast?.finish() }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        draw(context)
        val store = WidgetStore(context)
        // Also after an update of the app, which may have changed what a snapshot looks like.
        if (store.snapshot == null) {
            WidgetJob.schedule(context, delayMillis = 0)
            // An app that was never opened is not allowed to run a job.
            WidgetBridge.of(context).sync {}
        } else if (store.taps.all.isNotEmpty()) {
            // A restart of the phone loses a job that was planned only just before it.
            WidgetBridge.of(context).tapped()
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = draw(context)

    override fun onEnabled(context: Context) = WidgetBridge.of(context).placed(true)

    override fun onDisabled(context: Context) {
        WidgetBridge.of(context).placed(false)
        WidgetStore(context).forget()
    }
}

internal enum class WidgetAction {
    OPEN, ADD, UNDO, FINISH;

    fun pending(context: Context, id: String? = null): PendingIntent = PendingIntent.getBroadcast(
        context,
        ordinal,
        intent(context).putExtras(fillIn(id)),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun fillIn(id: String?): Intent = Intent().putExtra(NAME, name).putExtra(ID, id)

    companion object {
        const val ID = "id"
        private const val NAME = "name"
        private const val ACTION = "dev.oazzies.mangabaka_app.WIDGET_TAP"

        fun of(intent: Intent): WidgetAction? {
            if (intent.action != ACTION) return null
            val name = intent.getStringExtra(NAME)
            return entries.find { it.name == name }
        }

        private fun intent(context: Context) = Intent(context, ReadingWidget::class.java).setAction(ACTION)

        /** A list has one intent for all its rows, which each tap fills in, so it has to be mutable. */
        fun template(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            entries.size,
            intent(context),
            PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0,
        )
    }
}
