package com.ahmadrob.taahad

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews

/** Shared drawing for Taahad's widgets: one layout per size. */
abstract class SizedWidget : AppWidgetProvider() {
    abstract val tiny: Int
    abstract val small: Int
    abstract val wide: Int
    abstract val large: Int
    abstract fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) draw(context, manager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle
    ) {
        draw(context, manager, id)
    }

    private fun build(context: Context, layout: Int): RemoteViews {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val views = RemoteViews(context.packageName, layout)
        fill(context, prefs, views, layout)
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        views.setOnClickPendingIntent(
            R.id.w_root,
            PendingIntent.getActivity(
                context, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )
        return views
    }

    fun draw(context: Context, manager: AppWidgetManager, id: Int) {
        val views = if (Build.VERSION.SDK_INT >= 31) {
            // The launcher picks the biggest layout that fits each size.
            RemoteViews(
                mapOf(
                    SizeF(100f, 40f) to build(context, tiny),
                    SizeF(100f, 100f) to build(context, small),
                    SizeF(200f, 40f) to build(context, wide),
                    SizeF(200f, 100f) to build(context, large),
                )
            )
        } else {
            val o = manager.getAppWidgetOptions(id)
            val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110)
            val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 110)
            val layout = when {
                w >= 200 && h >= 100 -> large
                w >= 200 -> wide
                h >= 100 -> small
                else -> tiny
            }
            build(context, layout)
        }
        manager.updateAppWidget(id, views)
    }

    protected fun str(prefs: SharedPreferences, key: String, def: String = "") =
        prefs.getString("flutter.$key", null) ?: def
}

/** حفظي: how well your hifz holds, today's revision, and your pages. */
class TaahadWidget : SizedWidget() {
    override val tiny = R.layout.w_hifz_tiny
    override val small = R.layout.w_hifz_small
    override val wide = R.layout.w_hifz_wide
    override val large = R.layout.w_hifz_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        views.setTextViewText(R.id.w_ret, str(prefs, "widget_ret", "—"))
        views.setTextViewText(R.id.w_ret_label, str(prefs, "widget_ret_label", "ثبات الحفظ"))
        if (layout != tiny) views.setTextViewText(R.id.w_line, str(prefs, "widget_line", "مراجعة اليوم"))
        if (layout == wide || layout == large) views.setTextViewText(R.id.w_title, str(prefs, "widget_title", "تعاهد"))
        val cells = when (layout) { small -> 13; large -> 26; else -> 0 }
        if (cells == 0) return
        var strip = str(prefs, "widget_strip")
        if (cells == 13 && strip.length > 13) {
            // Every other page, so the short strip still covers the whole hifz.
            strip = strip.filterIndexed { i, _ -> i % 2 == 0 }
        }
        for (i in 0 until cells) {
            val cellId = context.resources.getIdentifier("c$i", "id", context.packageName)
            if (cellId == 0) continue
            if (i >= strip.length) {
                views.setViewVisibility(cellId, View.INVISIBLE)
                continue
            }
            views.setViewVisibility(cellId, View.VISIBLE)
            val color = when (strip[i]) {
                'm' -> R.color.w_strong
                's' -> R.color.w_steady
                'w' -> R.color.w_weak
                else -> R.color.w_fresh
            }
            views.setInt(cellId, "setColorFilter", context.getColor(color))
        }
    }

    companion object {
        fun updateAll(context: Context) {
            redraw(context, TaahadWidget::class.java) { TaahadWidget() }
            redraw(context, WeakWidget::class.java) { WeakWidget() }
            redraw(context, TodayWidget::class.java) { TodayWidget() }
            redraw(context, ChainWidget::class.java) { ChainWidget() }
            redraw(context, VerseWidget::class.java) { VerseWidget() }
        }

        private fun <T : SizedWidget> redraw(context: Context, cls: Class<T>, make: () -> T) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            val w = make()
            for (id in ids) w.draw(context, manager, id)
        }
    }
}

/** سور تحتاج مراجعة: the surahs with verses that need work, most first. */
class WeakWidget : SizedWidget() {
    override val tiny = R.layout.w_weak_tiny
    override val small = R.layout.w_weak_small
    override val wide = R.layout.w_weak_wide
    override val large = R.layout.w_weak_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        // One surah per line: "name|count".
        val rows = str(prefs, "widget_weak").split('\n').filter { it.contains('|') }
            .map { it.substringBefore('|') to it.substringAfter('|') }
        views.setTextViewText(R.id.k_count, str(prefs, "widget_weak_count", "—"))
        views.setTextViewText(R.id.k_label, str(prefs, "widget_weak_title", "سور تحتاج مراجعة"))
        if (layout == wide) {
            views.setTextViewText(
                R.id.k_list,
                if (rows.isEmpty()) str(prefs, "widget_weak_empty", "حفظك ثابت")
                else rows.joinToString("، ") { it.first }
            )
        }
        val n = when (layout) { small -> 2; large -> 5; else -> 0 }
        val ids = listOf(
            Triple(R.id.r0, R.id.r0_name, R.id.r0_count),
            Triple(R.id.r1, R.id.r1_name, R.id.r1_count),
            Triple(R.id.r2, R.id.r2_name, R.id.r2_count),
            Triple(R.id.r3, R.id.r3_name, R.id.r3_count),
            Triple(R.id.r4, R.id.r4_name, R.id.r4_count),
        )
        for (i in 0 until n) {
            val (row, name, count) = ids[i]
            if (i < rows.size) {
                views.setViewVisibility(row, View.VISIBLE)
                views.setTextViewText(name, rows[i].first)
                views.setTextViewText(count, rows[i].second)
            } else if (i == 0) {
                views.setViewVisibility(row, View.VISIBLE)
                views.setTextViewText(name, str(prefs, "widget_weak_empty", "حفظك ثابت"))
                views.setTextViewText(count, "")
            } else {
                views.setViewVisibility(row, View.GONE)
            }
        }
    }
}
