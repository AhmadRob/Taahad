package com.ahmadrob.taahad

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/**
 * Home-screen widget about your hifz: today's revision, retention, and a
 * strip of your pages in memory colours. Tap to open Taahad.
 */
class TaahadWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) draw(context, manager, id)
    }

    companion object {
        private const val CELLS = 26

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TaahadWidget::class.java))
            for (id in ids) draw(context, manager, id)
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            // shared_preferences keeps Flutter values here, with a "flutter." prefix.
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val title = prefs.getString("flutter.widget_title", null) ?: "تعاهد"
            val line = prefs.getString("flutter.widget_line", null) ?: "مراجعة اليوم"
            val retention = prefs.getString("flutter.widget_retention", null) ?: ""
            val strip = prefs.getString("flutter.widget_strip", null) ?: ""

            val views = RemoteViews(context.packageName, R.layout.taahad_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_line, line)
            views.setTextViewText(R.id.widget_retention, retention)

            views.setViewVisibility(R.id.widget_strip, if (strip.isEmpty()) View.GONE else View.VISIBLE)
            for (i in 0 until CELLS) {
                val cellId = context.resources.getIdentifier("cell$i", "id", context.packageName)
                if (cellId == 0) continue
                if (i >= strip.length) {
                    views.setViewVisibility(cellId, View.INVISIBLE)
                    continue
                }
                views.setViewVisibility(cellId, View.VISIBLE)
                val color = when (strip[i]) {
                    'm' -> R.color.w_accent
                    's' -> R.color.w_steady
                    'w' -> R.color.w_weak
                    else -> R.color.w_fresh
                }
                views.setInt(cellId, "setBackgroundColor", context.getColor(color))
            }

            val open = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val pending = PendingIntent.getActivity(
                context, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            manager.updateAppWidget(id, views)
        }
    }
}
