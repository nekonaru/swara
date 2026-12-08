package com.nikodwidharma.offline_music_player

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray

class SwaraWidgetViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        SwaraWidgetViewsFactory(applicationContext, intent.getIntExtra("widget_id", -1))
}

class SwaraWidgetViewsFactory(
    private val context: Context,
    private val widgetId: Int,
) :
    RemoteViewsService.RemoteViewsFactory {

    private data class Entry(
        val slotId: Int,
        val path: String,
        val title: String,
        val artist: String,
    )

    private var entries = emptyList<Entry>()

    override fun onCreate() = load()

    override fun onDataSetChanged() = load()

    private fun load() {
        val prefs = context.getSharedPreferences(
            SwaraWidgetProvider.PREFS,
            Context.MODE_PRIVATE,
        )
        val raw = prefs.getString(SwaraWidgetProvider.KEY_QUEUE, "[]") ?: "[]"
        val limit = if (widgetId >= 0) {
            prefs.getInt(
                "widget_queue_len_v5_$widgetId",
                prefs.getInt("widget_queue_len_v5", 5),
            )
        } else {
            prefs.getInt("widget_queue_len_v5", 5)
        }.coerceIn(3, 8)
        val out = ArrayList<Entry>()
        try {
            val array = JSONArray(raw)
            for (i in 0 until array.length()) {
                if (out.size >= limit) break
                val row = array.getJSONObject(i)
                out.add(
                    Entry(
                        slotId = row.optInt("slotId", -1),
                        path = row.optString("path", ""),
                        title = row.optString("title", ""),
                        artist = row.optString("artist", ""),
                    )
                )
            }
        } catch (_: Exception) {
            // An old or corrupt queue snapshot simply renders an empty list.
        }
        entries = out
    }

    override fun onDestroy() {
        entries = emptyList()
    }

    override fun getCount(): Int = entries.size

    override fun getViewAt(position: Int): RemoteViews {
        val entry = entries.getOrNull(position)
        val views = RemoteViews(
            context.packageName,
            R.layout.swara_widget_queue_row,
        )
        if (entry == null) return views
        views.setTextViewText(R.id.widget_queue_title, entry.title)
        views.setTextViewText(R.id.widget_queue_artist, entry.artist)
        val fillIn = Intent().apply {
            putExtra(
                "swara_widget_action",
                SwaraWidgetProvider.ACTION_PLAY_SLOT + ":${entry.slotId}:${entry.path}",
            )
        }
        views.setOnClickFillInIntent(R.id.widget_queue_row, fillIn)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long {
        // Stable ids must be unique per row. A slot id is the song's original
        // queue index and can be -1 for several rows, so fall back to the
        // position for those.
        val slot = entries.getOrNull(position)?.slotId ?: -1
        return if (slot >= 0) slot.toLong() else -(position + 1).toLong()
    }

    override fun hasStableIds(): Boolean = true
}
