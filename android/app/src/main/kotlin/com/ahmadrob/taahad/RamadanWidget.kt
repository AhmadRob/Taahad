package com.ahmadrob.taahad

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

/** مؤقّت رمضان: the days until Ramadan, and in Ramadan a running clock to
 *  iftar and to Fajr. The two dots come closer all the way and meet at the
 *  moment itself. */
class RamadanWidget : SizedWidget() {
    override val tiny = R.layout.w_ramadan_tiny
    override val small = R.layout.w_ramadan_small
    override val wide = R.layout.w_ramadan_wide
    override val large = R.layout.w_ramadan_large

    /** Another moment than now, for the pictures taken in CI. */
    var at: Long? = null
    private fun now() = at ?: System.currentTimeMillis()

    private class Moment(
        val big: String, val label: String, val near: Float,
        val until: Long = 0, val note: String = "", val short: String = "",
    )

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        val m = moment(prefs)
        views.setImageViewBitmap(R.id.m_mark, Brand.mark(m.near, Color.parseColor("#EAF6F4"), true))
        val clock = m.until > 0
        views.setViewVisibility(R.id.m_big, if (clock) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.m_clock, if (clock) View.VISIBLE else View.GONE)
        if (clock) {
            // It runs by itself, second by second, without waking the app.
            views.setChronometerCountDown(R.id.m_clock, true)
            views.setChronometer(
                R.id.m_clock, SystemClock.elapsedRealtime() + (m.until - now()), null, true
            )
        } else {
            views.setTextViewText(R.id.m_big, m.big)
        }
        // The smallest size has room for one word beside a running clock.
        views.setTextViewText(R.id.m_label, if (layout == tiny && clock) m.short else m.label)
        if (layout != large) return
        views.setTextViewText(R.id.m_note, m.note)
        views.setViewVisibility(R.id.m_note, if (m.note.isEmpty()) View.GONE else View.VISIBLE)
    }

    private fun moment(prefs: SharedPreferences): Moment {
        val ar = str(prefs, "widget_lang", "ar") == "ar"
        fun num(n: Int) =
            if (ar) n.toString().map { '٠' + (it - '0') }.joinToString("") else n.toString()
        val now = now()
        val today = Brand.day(now)
        // "first day,length" of this Ramadan or the next, and the one after.
        val months = str(prefs, "widget_ramadan").split(';').mapNotNull { s ->
            val p = s.split(',').mapNotNull { it.toIntOrNull() }
            if (p.size == 2) p[0] to p[1] else null
        }
        val times = times(prefs)
        val city = str(prefs, "widget_ramadan_city")

        // Between a fast and the next: a clock.
        for (i in times.indices) {
            val (fajr, maghrib) = times[i]
            if (i > 0) {
                val before = times[i - 1].second
                if (now in before until fajr) return Moment(
                    "", if (ar) "على الفجر" else "to Fajr", near(before, fajr, now), fajr,
                    (if (ar) "ليلة ${num(i)} من رمضان" else "Night $i of Ramadan") + place(city),
                    if (ar) "للفجر" else "Fajr"
                )
                if (now in fajr until maghrib) return Moment(
                    "", if (ar) "على الإفطار" else "to iftar", near(fajr, maghrib, now), maghrib,
                    (if (ar) "${num(i)} رمضان" else "Day $i of Ramadan") + place(city),
                    if (ar) "للإفطار" else "iftar"
                )
            }
        }
        val over = times.isNotEmpty() && now >= times.last().second
        for ((k, r) in months.withIndex()) {
            val (first, length) = r
            if (today >= first + length || (k == 0 && over)) continue
            if (today >= first) {
                val d = today - first + 1
                return Moment(
                    num(d), if (ar) "رمضان" else "Ramadan", d / length.toFloat(),
                    note = if (ar) "اختر مدينتك في الإعدادات لعدّ الإفطار"
                    else "Choose your city in Settings to count to iftar"
                )
            }
            val left = first - today
            val near = (1f - left / 60f).coerceIn(0f, 0.95f)
            val note = if (ar) "بتقويم أم القرى" else "By the Umm al-Qura calendar"
            return when {
                left == 1 -> Moment(
                    if (ar) "غدًا" else "Tomorrow", if (ar) "رمضان" else "Ramadan", near, note = note
                )
                ar && left == 2 -> Moment("يومان", "على رمضان", near, note = note)
                else -> Moment(
                    num(left),
                    if (!ar) "days to Ramadan"
                    else when (left % 100) {
                        in 3..10 -> "أيام على رمضان"
                        in 11..99 -> "يومًا على رمضان"
                        else -> "يوم على رمضان"
                    },
                    near, note = note
                )
            }
        }
        return Moment("—", if (ar) "افتح تعاهَد ليبدأ العدّ" else "Open Taahad to start", 0f)
    }

    private fun place(city: String) = if (city.isEmpty()) "" else " · $city"

    private fun near(from: Long, to: Long, now: Long) =
        ((now - from).toFloat() / (to - from)).coerceIn(0f, 0.95f)

    private fun times(prefs: SharedPreferences) =
        str(prefs, "widget_ramadan_times").split(';').mapNotNull { s ->
            val p = s.split(',').mapNotNull { it.toLongOrNull() }
            if (p.size == 2) p[0] to p[1] else null
        }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        super.onUpdate(context, manager, ids)
        if (ids.isNotEmpty()) again(context)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(redraw(context))
    }

    /** Draws again when the count changes: at midnight, Fajr and Maghrib. */
    fun again(context: Context) {
        try {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            val prefs =
                context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            val midnight = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_MONTH, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val next = (times(prefs).flatMap { listOf(it.first, it.second) } + midnight)
                .filter { it > now }.minOrNull() ?: return
            // Not a waking alarm: a sleeping phone draws it when it wakes.
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
                alarms.setExact(AlarmManager.RTC, next + 500, redraw(context))
            } else {
                alarms.set(AlarmManager.RTC, next + 500, redraw(context))
            }
        } catch (e: Exception) {
            Log.w("taahad", "Ramadan timer", e)
        }
    }

    private fun redraw(context: Context): PendingIntent {
        val me = ComponentName(context, RamadanWidget::class.java)
        val ids = AppWidgetManager.getInstance(context).getAppWidgetIds(me)
        return PendingIntent.getBroadcast(
            context, 9,
            Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).setComponent(me)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}
