package dev.oazzies.mangabaka_app.widget

import android.content.Context
import androidx.core.content.edit
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** What the widget shows and what was tapped on it, for while no Dart code runs. */
internal class WidgetStore(context: Context) {
    private val prefs = context.getSharedPreferences("home_widget", Context.MODE_PRIVATE)

    /** Filled by `widget_covers.dart`. */
    private val covers = File(context.filesDir, "home_widget")

    val snapshot: Snapshot? get() = prefs.getString(SNAPSHOT, null)?.let(Snapshot::parse)

    var taps: Taps
        get() = prefs.getString(TAPS, null)?.let(::tapsFrom) ?: Taps()
        set(value) = prefs.edit { putString(TAPS, value.toJson()) }

    private val order: List<String>
        get() = JSONArray(prefs.getString(ORDER, null) ?: "[]").let { List(it.length(), it::getString) }

    /** The rows of [snapshot] in the order to show them in. */
    fun rowsOf(snapshot: Snapshot): List<Row> {
        val rows = snapshot.rows.associateBy { it.id }
        return order.mapNotNull(rows::get)
    }

    fun publish(text: String) {
        val next = Snapshot.parse(text) ?: return
        val ids = next.rows.map { it.id }
        val open = taps
        prefs.edit {
            putString(SNAPSHOT, text)
            putString(ORDER, JSONArray(if (open.isTapping) inPlace(order, ids) else ids).toString())
            // After a sign-out the taps are nobody's.
            putString(TAPS, Taps(open.all.filter { it.account == next.account }).toJson())
        }
    }

    /** After the last widget is gone. What was tapped is still to be saved. */
    fun forget() {
        prefs.edit {
            remove(SNAPSHOT)
            remove(ORDER)
        }
        covers.deleteRecursively()
    }

    private companion object {
        const val SNAPSHOT = "snapshot"
        const val ORDER = "order"
        const val TAPS = "taps"
    }
}

private fun Taps.toJson() = JSONArray(
    all.map {
        JSONObject()
            .put("id", it.id)
            .put("account", it.account ?: JSONObject.NULL)
            .put("isVolume", it.isVolume)
            .put("from", it.from)
            .put("to", it.to)
            .put("sent", it.sent ?: JSONObject.NULL)
    },
).toString()

private fun tapsFrom(text: String) = JSONArray(text).let { taps ->
    Taps(
        List(taps.length()) {
            val tap = taps.getJSONObject(it)
            Tap(
                id = tap.getString("id"),
                account = tap.textOrNull("account"),
                isVolume = tap.getBoolean("isVolume"),
                from = tap.getInt("from"),
                to = tap.getInt("to"),
                sent = tap.intOrNull("sent"),
            )
        },
    )
}
