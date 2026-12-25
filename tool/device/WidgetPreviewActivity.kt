package com.ahmadrob.taahad

import android.app.Activity
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView

/** Every widget at every size, for the emulator check in CI. Never shipped:
 *  the workflow copies it in before building the check. */
class WidgetPreviewActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        actionBar?.hide()
        val dp = resources.displayMetrics.density
        val list = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding((12 * dp).toInt(), (40 * dp).toInt(), 0, 0)
            layoutDirection = View.LAYOUT_DIRECTION_LTR
            setBackgroundColor(0xFF8FA8B8.toInt())
        }
        fun row(vararg items: Triple<SizedWidget, Int, Pair<Int, Int>>) {
            val r = LinearLayout(this).apply { gravity = Gravity.TOP }
            for ((w, layout, size) in items) {
                val box = FrameLayout(this)
                box.addView(w.build(this, layout).apply(applicationContext, box))
                r.addView(box, LinearLayout.LayoutParams(
                    (size.first * dp).toInt(), (size.second * dp).toInt()
                ).apply { setMargins(0, 0, (10 * dp).toInt(), (10 * dp).toInt()) })
            }
            list.addView(r)
        }
        for (w in listOf(TodayWidget(), ChainWidget(), TaahadWidget())) {
            row(Triple(w, w.tiny, 160 to 56), Triple(w, w.small, 160 to 150))
            row(Triple(w, w.wide, 330 to 66))
            row(Triple(w, w.large, 330 to 150))
        }
        // The Ramadan timer: now, and at moments of the coming Ramadan.
        val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        val times = (prefs.getString("flutter.widget_ramadan_times", "") ?: "").split(';')
            .mapNotNull { s -> s.split(',').mapNotNull { it.toLongOrNull() }.takeIf { it.size == 2 } }
        val hour = 3_600_000L
        val moments = listOf<Long?>(null) + if (times.size < 13) emptyList() else listOf(
            times[0][0] - 24 * hour, times[0][0], times[12][1] - 3 * hour, times[12][0] - hour)
        for (m in moments) {
            val w = RamadanWidget().apply { at = m }
            row(Triple(w, w.tiny, 160 to 56), Triple(w, w.small, 160 to 150))
            row(Triple(w, w.wide, 330 to 66))
            row(Triple(w, w.large, 330 to 150))
        }
        val scroll = ScrollView(this).apply { addView(list) }
        setContentView(scroll)
        val y = intent.getIntExtra("y", 0)
        scroll.post { scroll.scrollTo(0, (y * dp).toInt()) }
    }
}
