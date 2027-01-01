package dev.oazzies.mangabaka_app.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TapsTest {
    private fun row(value: Int = 45, last: Int? = null, id: String = "1", isVolume: Boolean = false) =
        Row(id, "Title", null, false, isVolume, value, last, false, "Ch. {value}")

    private fun taps(times: Int, row: Row = row()) =
        (1..times).fold(Taps()) { taps, _ -> taps.add(row, "me") }

    @Test
    fun `taps on one series come to one number`() {
        val taps = taps(3)
        assertEquals(48, taps.valueOf(row()))
        assertEquals(listOf(Tap("1", "me", false, from = 45, to = 48)), taps.all)
    }

    @Test
    fun `undo takes back one tap at a time and leaves nothing behind`() {
        val one = taps(2).undo(row())
        assertEquals(46, one.valueOf(row()))
        assertTrue(one.canUndo(row()))
        val none = one.undo(row())
        assertEquals(Taps(), none)
        assertFalse(none.canUndo(row()))
        assertEquals(none, none.undo(row()))
    }

    @Test
    fun `a +1 stops at the last one`() {
        val row = row(value = 90, last = 91)
        val taps = taps(5, row)
        assertEquals(91, taps.valueOf(row))
        assertFalse(taps.canAdd(row))
        assertTrue(taps.canUndo(row))
    }

    @Test
    fun `what is being saved can't be undone`() {
        val saving = taps(2).startSaving()
        assertFalse(saving.canUndo(row()))
        assertEquals(saving, saving.undo(row()))
        assertEquals(Taps(), saving.endSaving())
    }

    @Test
    fun `a tap made while saving is kept for the next time`() {
        val during = taps(1).startSaving().add(row(), "me")
        assertTrue(during.canUndo(row()))
        // The app shows the saved number before it says that it is done.
        assertEquals(47, during.valueOf(row(value = 46)))
        val after = during.endSaving()
        assertEquals(listOf(Tap("1", "me", false, from = 46, to = 47)), after.all)
    }

    @Test
    fun `undone again while saving, only the saved one counts`() {
        val during = taps(1).startSaving().add(row(), "me").undo(row())
        assertEquals(46, during.valueOf(row()))
        assertEquals(Taps(), during.endSaving())
    }

    @Test
    fun `taps that could not be saved stay for the next time`() {
        val failed = taps(2).startSaving()
        assertEquals(47, failed.valueOf(row()))
        val later = failed.add(row(), "me").startSaving()
        assertEquals(48, later.all.single().sent)
        assertEquals(Taps(), later.endSaving())
    }

    @Test
    fun `what was tried may be saved, so only newer taps can be undone`() {
        val failed = taps(2).startSaving()
        assertFalse(failed.canUndo(row()))
        val again = failed.add(row(), "me")
        assertTrue(again.canUndo(row()))
        assertEquals(failed, again.undo(row()))
    }

    @Test
    fun `a higher number in the account wins`() {
        val newer = row(value = 60)
        val taps = taps(1)
        assertEquals(60, taps.valueOf(newer))
        assertFalse(taps.canUndo(newer))
        assertEquals(61, taps.add(newer, "me").valueOf(newer))
        assertEquals(60, taps.add(newer, "me").undo(newer).valueOf(newer))
    }

    @Test
    fun `chapters and volumes of a series are apart`() {
        val volumes = row(value = 3, isVolume = true)
        assertEquals(3, taps(2).valueOf(volumes))
        assertFalse(taps(2).canUndo(volumes))
    }

    @Test
    fun `series stay put only while somebody taps`() {
        assertFalse(Taps().isTapping)
        assertTrue(taps(1).isTapping)
        assertFalse(taps(1).startSaving().isTapping)
        assertTrue(taps(1).startSaving().add(row(), "me").isTapping)
    }

    @Test
    fun `known series keep their places and new ones follow`() {
        assertEquals(listOf("a", "c", "x"), inPlace(listOf("a", "b", "c"), listOf("c", "x", "a")))
    }
}
