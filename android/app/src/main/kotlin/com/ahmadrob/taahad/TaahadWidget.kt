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

    fun build(context: Context, layout: Int): RemoteViews {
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

/** محفوظي: your pages as diamonds in their memory colours, and the surahs
 *  with verses that need work, most first. */
class TaahadWidget : SizedWidget() {
    override val tiny = R.layout.w_hifz_tiny
    override val small = R.layout.w_hifz_small
    override val wide = R.layout.w_hifz_wide
    override val large = R.layout.w_hifz_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        if (layout == tiny || layout == wide) {
            views.setTextViewText(R.id.h_label, str(prefs, "widget_ret_label", "ثبات الحفظ"))
        }
        if (layout == tiny) {
            views.setTextViewText(R.id.h_ret, str(prefs, "widget_ret", "—"))
            return
        }
        if (layout == wide) {
            views.setTextViewText(
                R.id.h_label,
                str(prefs, "widget_ret_label", "ثبات الحفظ") + " " + str(prefs, "widget_ret", "—")
            )
        }
        val strip = str(prefs, "widget_strip")
        if (strip.isNotEmpty()) {
            views.setImageViewBitmap(R.id.h_grid, Brand.grid(strip.map {
                context.getColor(
                    when (it) {
                        'm' -> R.color.w_strong
                        's' -> R.color.w_steady
                        'w' -> R.color.w_weak
                        else -> R.color.w_fresh
                    }
                )
            }))
        }
        views.setTextViewText(R.id.h_weak, str(prefs, "widget_weak_title", "محفوظي"))
        if (layout != large) return
        // One surah per line: "name|count".
        val rows = str(prefs, "widget_weak").split('\n').filter { it.contains('|') }
        val ids = listOf(
            Triple(R.id.r0, R.id.r0_name, R.id.r0_count),
            Triple(R.id.r1, R.id.r1_name, R.id.r1_count),
            Triple(R.id.r2, R.id.r2_name, R.id.r2_count),
        )
        for ((i, id) in ids.withIndex()) {
            val row = rows.getOrNull(i)
            views.setViewVisibility(id.first, if (row == null) View.GONE else View.VISIBLE)
            if (row == null) continue
            views.setTextViewText(id.second, row.substringBefore('|'))
            views.setTextViewText(id.third, row.substringAfter('|'))
        }
    }

    companion object {
        fun updateAll(context: Context) {
            redraw(context, TodayWidget::class.java) { TodayWidget() }
            redraw(context, ChainWidget::class.java) { ChainWidget() }
            redraw(context, TaahadWidget::class.java) { TaahadWidget() }
            redraw(context, RamadanWidget::class.java) {
                RamadanWidget().also { it.again(context) }
            }
        }

        private fun <T : SizedWidget> redraw(context: Context, cls: Class<T>, make: () -> T) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            val w = make()
            for (id in ids) w.draw(context, manager, id)
        }
    }
}
