package com.ahmadrob.taahad

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.text.TextPaint
import android.widget.RemoteViews
import java.util.Calendar
import java.util.TimeZone

/** The brand's diamonds, drawn as pictures for the widgets. */
object Brand {
    private const val REACH = 208.1f

    /** A diamond with rounded tips that reaches [r] from its middle. */
    private fun diamond(cx: Float, cy: Float, r: Float): Path {
        val s = r / REACH
        val h = 155.55f * s
        val path = Path()
        path.addRoundRect(RectF(-h, -h, h, h), 28.6f * s, 28.6f * s, Path.Direction.CW)
        path.transform(Matrix().apply {
            setRotate(45f)
            postTranslate(cx, cy)
        })
        return path
    }

    private fun paint(color: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }

    private fun meet(a: Path, b: Path) = Path().apply { op(a, b, Path.Op.INTERSECT) }

    /** The two dots: [t] 0 is apart, 1 is the symbol. */
    fun mark(t: Float, overlap: Int, reverse: Boolean): Bitmap {
        val spread = 2.6f - 1.6f * t
        val w = 420
        val scale = w / (2 * (101 * 2.6f + REACH))
        val h = (2 * (36 * 2.6f + REACH) * scale).toInt()
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val dx = 101 * spread * scale
        val dy = 36 * spread * scale
        val a = diamond(w / 2f - dx, h / 2f + dy, REACH * scale)
        val b = diamond(w / 2f + dx, h / 2f - dy, REACH * scale)
        c.drawPath(a, paint(Color.parseColor(if (reverse) "#3C9A8E" else "#62BBB0")))
        c.drawPath(b, paint(Color.parseColor(if (reverse) "#2C8A7E" else "#3FA195")))
        c.drawPath(meet(a, b), paint(overlap))
        return bmp
    }

    /** Seven days on dark green, Sunday at the right, with their names. */
    fun chain(context: Context, done: Set<Int>, today: Int, names: List<String>): Bitmap {
        val d = 132f
        val step = d * 268f / 416.2f
        val w = (step * 6 + d).toInt()
        val withNames = names.size == 7
        val h = d.toInt() + if (withNames) 40 else 0
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        fun x(i: Int) = w - d / 2 - i * step
        val links = (0 until 7).map { diamond(x(it), d / 2, d / 2) }
        val off = paint(Color.parseColor("#1B4F47"))
        val on = paint(Color.parseColor("#3C9A8E"))
        for (i in 0 until 7) if (i !in done) c.drawPath(links[i], off)
        for (i in 0 until 7) if (i in done) c.drawPath(links[i], on)
        for (i in 0 until 6) {
            val both = i in done && (i + 1) in done
            c.drawPath(
                meet(links[i], links[i + 1]),
                paint(Color.parseColor(if (both) "#EAF6F4" else "#0B332C"))
            )
        }
        if (today !in done) {
            // Today, still to do.
            c.drawPath(diamond(x(today), d / 2, d / 2 - 2), paint(Color.parseColor("#EAF6F4")).apply {
                style = Paint.Style.STROKE
                strokeWidth = 4f
            })
        }
        if (withNames) {
            val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                textAlign = Paint.Align.CENTER
                typeface = font(context)
                textSize = 23f
            }
            for (i in 0 until 7) {
                p.color = Color.parseColor(if (i == today) "#FFFFFF" else "#9FC4BC")
                c.drawText(names[i], x(i), d + 30f, p)
            }
        }
        return bmp
    }

    /** The app's own font. */
    private fun font(context: Context): Typeface = try {
        Typeface.createFromAsset(
            context.assets, "flutter_assets/assets/fonts/IBMPlexSansArabic-Medium.ttf"
        )
    } catch (e: Exception) {
        Typeface.DEFAULT
    }

    /** Pages as diamonds, five and four to a row, first page at the right. */
    fun grid(colors: List<Int>): Bitmap {
        val pitch = 84f
        val r = pitch * 0.44f
        val rowH = pitch * 0.56f
        // Where each page goes.
        val at = ArrayList<Pair<Float, Float>>()
        var row = 0
        var col = 0
        for (i in colors.indices) {
            val short = row % 2 == 1
            at.add(Pair(5 * pitch - pitch * (col + if (short) 1f else 0.5f), r + row * rowH))
            if (++col == if (short) 4 else 5) {
                col = 0
                row++
            }
        }
        val rows = if (col == 0) row else row + 1
        val bmp = Bitmap.createBitmap(
            (5 * pitch).toInt(), (2 * r + (rows - 1) * rowH).toInt().coerceAtLeast(1),
            Bitmap.Config.ARGB_8888
        )
        val c = Canvas(bmp)
        for ((i, p) in at.withIndex()) c.drawPath(diamond(p.first, p.second, r), paint(colors[i]))
        return bmp
    }

    /** Days since 1970 in local time, as the app counts them. */
    fun today(): Int = day(System.currentTimeMillis())

    fun day(now: Long): Int {
        return Math.floorDiv(now + TimeZone.getDefault().getOffset(now), 86_400_000L).toInt()
    }
}

/** مراجعة اليوم: the two dots, closer with every verse revised. */
class TodayWidget : SizedWidget() {
    override val tiny = R.layout.w_today_tiny
    override val small = R.layout.w_today_small
    override val wide = R.layout.w_today_wide
    override val large = R.layout.w_today_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        // Numbers saved on another day no longer count: a new day starts at 0.
        val fresh = str(prefs, "widget_day") == Brand.today().toString()
        val share = if (fresh) str(prefs, "widget_share", "0").toFloatOrNull() ?: 0f else 0f
        // Done: the widget itself turns the brand's green.
        val done = share >= 1f
        views.setInt(
            R.id.w_root, "setBackgroundResource",
            if (done) R.drawable.widget_deep else R.drawable.widget_bg
        )
        views.setImageViewBitmap(
            R.id.t_mark,
            Brand.mark(
                share, if (done) Color.parseColor("#EAF6F4") else context.getColor(R.color.w_overlap),
                done
            )
        )
        views.setTextViewText(
            R.id.t_count,
            if (done && layout != tiny) str(prefs, "widget_met", "التقت النقطتان")
            else str(prefs, if (fresh) "widget_count" else "widget_count_zero", "—")
        )
        views.setTextColor(
            R.id.t_count, context.getColor(if (done) R.color.w_on_deep else R.color.w_headline)
        )
        if (layout == tiny) return
        val label = str(prefs, "widget_count_label", "آية اليوم")
        views.setTextViewText(
            R.id.t_label, if (done) str(prefs, "widget_count") + " " + label else label
        )
        views.setTextColor(
            R.id.t_label, context.getColor(if (done) R.color.w_on_deep_muted else R.color.w_muted)
        )
    }
}

/** سلسلة الأسبوع: this week's days of revision. */
class ChainWidget : SizedWidget() {
    override val tiny = R.layout.w_chain_tiny
    override val small = R.layout.w_chain_small
    override val wide = R.layout.w_chain_wide
    override val large = R.layout.w_chain_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        val days = str(prefs, "widget_days").split(',').mapNotNull { it.toIntOrNull() }.toSet()
        val sunday = Brand.today() - (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) - 1)
        val names = if (layout != large) emptyList() else
            str(prefs, "widget_day_names").split(',')
        views.setImageViewBitmap(
            R.id.c_chain,
            Brand.chain(
                context, (0 until 7).filter { (sunday + it) in days }.toSet(),
                Brand.today() - sunday, names
            )
        )
        if (layout == tiny || layout == wide) return
        views.setTextViewText(R.id.c_title, str(prefs, "widget_chain_title", "سلسلة الأسبوع"))
        views.setTextViewText(R.id.c_streak, str(prefs, "widget_streak"))
    }
}
