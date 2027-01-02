package dev.oazzies.mangabaka_app.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.util.LruCache
import androidx.core.graphics.createBitmap
import androidx.core.graphics.scale
import kotlin.math.max

/** Covers in the size they are shown in: all bitmaps of a widget share one limit. */
internal object WidgetCovers {
    /** All rows are drawn again for each tap. */
    private val drawn = LruCache<String, Bitmap>(MAX_DRAWN)

    /** Null without a cover on the device. */
    fun read(context: Context, row: Row, widthDp: Int): Bitmap? {
        val path = row.cover ?: return null
        val key = "$path $widthDp ${row.isBlurred}"
        return drawn.get(key) ?: read(context, path, row.isBlurred, widthDp)?.also { drawn.put(key, it) }
    }

    private fun read(context: Context, path: String, isBlurred: Boolean, widthDp: Int): Bitmap? {
        val density = context.resources.displayMetrics.density
        val width = (widthDp * density).toInt()
        val height = width * 3 / 2
        val source = decode(path, width, height) ?: return null
        val shown = if (isBlurred) blur(source) else source
        return fit(shown, width, height, radius = RADIUS_DP * density)
    }

    private fun decode(path: String, width: Int, height: Int): Bitmap? {
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, options)
        if (options.outWidth <= 0 || options.outHeight <= 0) return null
        var sample = 1
        while (options.outWidth / (sample * 2) >= width && options.outHeight / (sample * 2) >= height) {
            sample *= 2
        }
        return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    /** Widgets have no blur of their own before Android 12. Growing in steps leaves no blocks. */
    private fun blur(source: Bitmap): Bitmap {
        var bitmap = source.scale(BLUR_WIDTH, BLUR_WIDTH * 3 / 2)
        repeat(3) { bitmap = bitmap.scale(bitmap.width * 2, bitmap.height * 2) }
        return bitmap
    }

    private fun fit(source: Bitmap, width: Int, height: Int, radius: Float): Bitmap {
        val scale = max(width.toFloat() / source.width, height.toFloat() / source.height)
        val place = Matrix().apply {
            setScale(scale, scale)
            postTranslate((width - source.width * scale) / 2, (height - source.height * scale) / 2)
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
                .apply { setLocalMatrix(place) }
        }
        return createBitmap(width, height).also {
            Canvas(it).drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), radius, radius, paint)
        }
    }

    private const val MAX_DRAWN = 24
    private const val RADIUS_DP = 8
    private const val BLUR_WIDTH = 6
}
