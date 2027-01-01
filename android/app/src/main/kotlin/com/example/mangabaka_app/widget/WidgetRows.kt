package dev.oazzies.mangabaka_app.widget

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import dev.oazzies.mangabaka_app.R

/** Hands the launcher the rows of the list. */
class WidgetRows : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Factory(applicationContext)

    private class Factory(private val context: Context) : RemoteViewsFactory {
        @Volatile
        private var views: WidgetViews? = null

        private fun rowAt(position: Int) = views?.rows?.getOrNull(position)

        override fun onCreate() {}
        override fun onDestroy() {}
        override fun onDataSetChanged() {
            views = WidgetViews.read(context)
        }

        override fun getCount() = views?.rows?.size ?: 0
        override fun getViewAt(position: Int): RemoteViews =
            rowAt(position)?.let { views?.row(it) } ?: loadingView

        override fun getLoadingView() = RemoteViews(context.packageName, R.layout.widget_row_loading)
        override fun getViewTypeCount() = 2
        override fun hasStableIds() = true
        override fun getItemId(position: Int) =
            rowAt(position)?.id?.let { it.toLongOrNull() ?: it.hashCode().toLong() } ?: position.toLong()
    }
}
