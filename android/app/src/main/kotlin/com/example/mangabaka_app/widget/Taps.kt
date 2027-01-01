package dev.oazzies.mangabaka_app.widget

/** A series on the widget, as the app published it. */
internal data class Row(
    val id: String,
    val title: String,
    val cover: String?,
    val isBlurred: Boolean,
    val isVolume: Boolean,
    val value: Int,
    /** How far a +1 may go; null without an end. */
    val last: Int?,
    val asksAtLast: Boolean,
    val progress: String,
) {
    val stableId get() = id.toLongOrNull() ?: id.hashCode().toLong()
}

/** What was tapped on one series since the app last saved it. */
internal data class Tap(
    val id: String,
    val account: String?,
    val isVolume: Boolean,
    val from: Int,
    val to: Int,
    /** The number last handed over to be saved. It may be saved even when that seemed to fail. */
    val sent: Int? = null,
) {
    val canUndo get() = to > (sent ?: from)
}

/** Kept on the Android side: a tap has to show at once, also while the app is closed. */
internal data class Taps(val all: List<Tap> = emptyList()) {
    private fun of(row: Row) = all.find { it.id == row.id && it.isVolume == row.isVolume }

    /** The app never lowers a number for a tap, so neither does the widget. */
    fun valueOf(row: Row) = maxOf(of(row)?.to ?: 0, row.value)

    fun canAdd(row: Row) = row.last == null || valueOf(row) < row.last

    fun canUndo(row: Row) = of(row)?.let { it.canUndo && it.to > row.value } == true

    fun add(row: Row, account: String?): Taps {
        if (!canAdd(row)) return this
        val old = of(row)
        val tap = Tap(
            id = row.id,
            account = account,
            isVolume = row.isVolume,
            from = maxOf(old?.from ?: 0, row.value),
            to = valueOf(row) + 1,
            sent = old?.sent,
        )
        return Taps(all.filter { it != old } + tap)
    }

    /** Takes back one tap. What was handed over stays. */
    fun undo(row: Row): Taps {
        val old = of(row)?.takeIf { canUndo(row) } ?: return this
        val tap = old.copy(to = old.to - 1)
        val isNothing = tap.sent == null && tap.to <= tap.from
        return Taps(all.mapNotNull { if (it != old) it else tap.takeIf { !isNothing } })
    }

    fun startSaving() = Taps(all.map { it.copy(sent = it.to) })

    fun endSaving() = Taps(
        all.mapNotNull {
            when (it.sent) {
                null -> it
                it.to -> null
                else -> it.copy(from = it.sent, sent = null)
            }
        },
    )

    /** Whether the user is tapping, and the series should not move. */
    val isTapping get() = all.any { it.to != it.sent }
}

/** [next] with the series of [shown] in the places they have; new ones follow. */
internal fun inPlace(shown: List<String>, next: List<String>): List<String> {
    val places = shown.withIndex().associate { (place, id) -> id to place }
    return next.sortedBy { places[it] ?: Int.MAX_VALUE }
}
