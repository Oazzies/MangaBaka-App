package dev.oazzies.mangabaka_app.widget

import android.util.Log
import org.json.JSONException
import org.json.JSONObject

internal class Palette(json: JSONObject) {
    val surface = json.getInt("surface")
    val cover = json.getInt("cover")
    val outline = json.getInt("outline")
    val text = json.getInt("text")
    val muted = json.getInt("muted")
    val accent = json.getInt("accent")
    val onAccent = json.getInt("onAccent")
}

/** What `widget_snapshot.dart` publishes. */
internal class Snapshot private constructor(json: JSONObject) {
    val hasRows = json.getString("view") == "rows"
    val account = json.textOrNull("account")
    val light = Palette(json.getJSONObject("light"))
    val dark = Palette(json.getJSONObject("dark"))
    val message: String = json.getString("message")
    val button: String = json.getString("button")
    val addLabel: String = json.getString("addLabel")
    val undoLabel: String = json.getString("undoLabel")
    val finishLabel: String = json.getString("finishLabel")
    val rows = json.getJSONArray("rows").let { rows ->
        List(rows.length()) { rows.getJSONObject(it).toRow() }
    }

    companion object {
        /** Null for one of another version of the app, which soon publishes a new one. */
        fun parse(text: String): Snapshot? = try {
            Snapshot(JSONObject(text))
        } catch (e: JSONException) {
            Log.w("ReadingWidget", "Unreadable snapshot", e)
            null
        }
    }
}

private fun JSONObject.toRow() = Row(
    id = getString("id"),
    title = getString("title"),
    cover = textOrNull("cover"),
    isBlurred = getBoolean("isBlurred"),
    isVolume = getBoolean("isVolume"),
    value = getInt("value"),
    last = intOrNull("last"),
    asksAtLast = getBoolean("asksAtLast"),
    progress = getString("progress"),
)

internal fun JSONObject.textOrNull(name: String): String? =
    if (isNull(name)) null else getString(name)

internal fun JSONObject.intOrNull(name: String): Int? =
    if (isNull(name)) null else getInt(name)
