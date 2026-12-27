package com.ahmadrob.taahad

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.FrameLayout
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/** The widgets shown inside the app, to be put on the home screen from there. */
object WidgetShelf {
    private class Item(val make: () -> SizedWidget, val cls: Class<*>, val wide: Boolean)

    private val items = mapOf(
        "today" to Item({ TodayWidget() }, TodayWidget::class.java, false),
        "ramadan" to Item({ RamadanWidget() }, RamadanWidget::class.java, false),
        "chain" to Item({ ChainWidget() }, ChainWidget::class.java, true),
        "hifz" to Item({ TaahadWidget() }, TaahadWidget::class.java, true),
    )

    /** Answers what is about the shelf; false for anything else. */
    fun handle(context: Context, call: MethodCall, result: MethodChannel.Result): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        val item = items[call.arguments as? String]
        try {
            when (call.method) {
                "canPin" -> result.success(
                    Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported)
                "placed" -> result.success(items.filterValues {
                    manager.getAppWidgetIds(ComponentName(context, it.cls)).isNotEmpty()
                }.keys.toList())
                "picture" -> result.success(item?.let { picture(context, it) })
                "pin" -> result.success(
                    item != null && Build.VERSION.SDK_INT >= 26 &&
                        manager.requestPinAppWidget(
                            ComponentName(context, item.cls),
                            // What Android shows in its window: the user's own.
                            Bundle().apply {
                                putParcelable(
                                    AppWidgetManager.EXTRA_APPWIDGET_PREVIEW,
                                    views(context, item)
                                )
                            }, null))
                else -> return false
            }
        } catch (e: Exception) {
            Log.w("taahad", "Widgets in the app", e)
            result.success(null)
        }
        return true
    }

    private fun views(context: Context, item: Item) =
        item.make().let { it.build(context, if (item.wide) it.large else it.small) }

    /** The widget as it looks now, as a PNG. */
    private fun picture(context: Context, item: Item): ByteArray {
        val scale = context.resources.displayMetrics.density
        val w = ((if (item.wide) 320 else 152) * scale).toInt()
        val h = (152 * scale).toInt()
        val root = FrameLayout(context)
        root.layoutDirection = context.resources.configuration.layoutDirection
        val v = views(context, item).apply(context, root)
        root.addView(v, FrameLayout.LayoutParams(w, h))
        root.measure(
            View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
        root.layout(0, 0, w, h)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        root.draw(Canvas(bmp))
        return ByteArrayOutputStream().also {
            bmp.compress(Bitmap.CompressFormat.PNG, 100, it)
        }.toByteArray()
    }
}
