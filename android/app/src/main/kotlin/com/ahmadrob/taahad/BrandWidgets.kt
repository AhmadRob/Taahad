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
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.text.TextUtils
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
    fun mark(t: Float, overlap: Int): Bitmap {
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
        c.drawPath(a, paint(Color.parseColor("#62BBB0")))
        c.drawPath(b, paint(Color.parseColor("#3FA195")))
        c.drawPath(meet(a, b), paint(overlap))
        return bmp
    }

    /** Seven days on dark green, Sunday at the right. */
    fun chain(done: Set<Int>): Bitmap {
        val d = 120f
        val step = d * 268f / 416.2f
        val w = (step * 6 + d).toInt()
        val bmp = Bitmap.createBitmap(w, d.toInt(), Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val links = (0 until 7).map { diamond(w - d / 2 - it * step, d / 2, d / 2) }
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
        return bmp
    }

    /** A verse in the Uthmanic Hafs font. White; the layout tints it. */
    fun verse(context: Context, text: String, w: Int, h: Int, lines: Int): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        if (text.isEmpty()) return bmp
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            typeface = try {
                Typeface.createFromAsset(
                    context.assets, "flutter_assets/assets/fonts/UthmanicHafs.ttf"
                )
            } catch (e: Exception) {
                Typeface.DEFAULT
            }
        }
        fun lay(size: Float, max: Int): StaticLayout {
            p.textSize = size
            return StaticLayout.Builder.obtain(text, 0, text.length, p, w)
                .setAlignment(Layout.Alignment.ALIGN_CENTER)
                .setTextDirection(TextDirectionHeuristics.RTL)
                .setMaxLines(max)
                .setEllipsize(TextUtils.TruncateAt.END)
                .build()
        }
        // The largest size at which the whole verse fits.
        var size = if (lines == 1) h * 0.62f else 84f
        val least = if (lines == 1) h * 0.4f else 44f
        while (size > least && lay(size, 99).let { it.height > h || it.lineCount > lines }) {
            size -= 3f
        }
        var max = lines
        var layout = lay(size, max)
        while (layout.height > h && max > 1) layout = lay(size, --max)
        val c = Canvas(bmp)
        c.translate(0f, (h - layout.height) / 2f)
        layout.draw(c)
        return bmp
    }

    /** Days since 1970 in local time, as the app counts them. */
    fun today(): Int {
        val now = System.currentTimeMillis()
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
        views.setImageViewBitmap(R.id.t_mark, Brand.mark(share, context.getColor(R.color.w_overlap)))
        views.setTextViewText(
            R.id.t_count, str(prefs, if (fresh) "widget_count" else "widget_count_zero", "—")
        )
        if (layout == small || layout == large) {
            views.setTextViewText(R.id.t_label, str(prefs, "widget_count_label", "آية اليوم"))
        }
        if (layout == wide || layout == large) {
            views.setTextViewText(
                R.id.t_line,
                str(prefs, if (fresh) "widget_line" else "widget_title", "مراجعة اليوم")
            )
        }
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
        views.setImageViewBitmap(
            R.id.c_chain, Brand.chain((0 until 7).filter { (sunday + it) in days }.toSet())
        )
        if (layout == tiny) return
        views.setTextViewText(R.id.c_title, str(prefs, "widget_chain_title", "سلسلة الأسبوع"))
        views.setTextViewText(R.id.c_streak, str(prefs, "widget_streak"))
        if (layout == large) {
            val fresh = str(prefs, "widget_day") == Brand.today().toString()
            views.setTextViewText(
                R.id.c_line,
                str(prefs, if (fresh) "widget_line" else "widget_title", "مراجعة اليوم")
            )
        }
    }
}

/** A verse from the revision that is due. */
class VerseWidget : SizedWidget() {
    override val tiny = R.layout.w_verse_tiny
    override val small = R.layout.w_verse_small
    override val wide = R.layout.w_verse_wide
    override val large = R.layout.w_verse_large

    override fun fill(context: Context, prefs: SharedPreferences, views: RemoteViews, layout: Int) {
        val text = str(prefs, "widget_verse")
        val bmp = when (layout) {
            tiny -> Brand.verse(context, text, 390, 96, 1)
            small -> Brand.verse(context, text, 390, 240, 3)
            wide -> Brand.verse(context, text, 840, 110, 1)
            else -> Brand.verse(context, text, 840, 270, 3)
        }
        views.setImageViewBitmap(R.id.v_text, bmp)
        if (layout == small || layout == large) {
            views.setTextViewText(R.id.v_title, str(prefs, "widget_verse_title", "من آيات مراجعتك"))
            views.setTextViewText(R.id.v_ref, str(prefs, "widget_verse_ref"))
        }
    }
}
