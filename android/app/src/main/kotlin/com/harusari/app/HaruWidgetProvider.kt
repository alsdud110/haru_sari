package com.harusari.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** 바탕화면 위젯: 오늘 달성률과 미니미. 값은 앱이 lib/data/home_widgets.dart 에서 넘긴다. */
class HaruWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context, widgetData))
        }
    }

    private fun SharedPreferences.int(key: String): Int =
        try { getInt(key, 0) } catch (_: ClassCastException) { getLong(key, 0L).toInt() }

    private fun SharedPreferences.long(key: String): Long =
        try { getLong(key, 0L) } catch (_: ClassCastException) { getInt(key, 0).toLong() }

    /** 크리스마스 기간: 앱이 넘긴 시각(밀리초) 사이. 끝 시각까지 남은 날 - 1 = 1월 10일까지 남은 날 */
    private fun xmasDaysLeft(d: SharedPreferences, now: Long): Int? {
        val start = d.long("xmasStart")
        val end = d.long("xmasEnd")
        if (start == 0L || now < start || now >= end) return null
        return Math.ceil((end - now) / 86_400_000.0).toInt() - 1
    }

    /** 픽셀 눈송이 (늘 같은 자리). 정사각형으로 크게 그려 위젯 비율과 상관없이 늘어나거나 흐려지지 않게 */
    private fun snow(): Bitmap {
        val w = 1200
        val h = 1200
        val u = 6f
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val p = Paint()
        var seed = 7L
        fun next(): Float {
            seed = (seed * 1_103_515_245 + 12_345) and 0xFFFFFFFFL
            return ((seed shr 8) and 0xFFFF) / 65_535f
        }
        repeat(60) {
            val x = next() * w
            val y = next() * h
            val big = next() > 0.7f
            p.color = Color.argb(if (big) 128 else 71, 255, 255, 255)
            val cells = if (big) listOf(0 to -1, -1 to 0, 0 to 0, 1 to 0, 0 to 1) else listOf(0 to 0)
            for ((dx, dy) in cells) c.drawRect(x + dx * u, y + dy * u, x + dx * u + u, y + dy * u + u, p)
        }
        return bmp
    }

    private fun build(context: Context, d: SharedPreferences): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.haru_widget)
        v.setOnClickPendingIntent(R.id.widget_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))

        val path = d.getString("minimi", null)
        val bmp = path?.let { if (File(it).exists()) BitmapFactory.decodeFile(it) else null }
        if (bmp != null) v.setImageViewBitmap(R.id.widget_minimi, bmp) else v.setImageViewResource(R.id.widget_minimi, R.drawable.widget_minimi_default)

        val xmasLeft = xmasDaysLeft(d, System.currentTimeMillis())
        val xmas = xmasLeft != null
        v.setInt(R.id.widget_root, "setBackgroundResource", if (xmas) R.drawable.widget_bg_xmas else R.drawable.widget_bg)
        v.setViewVisibility(R.id.widget_snow, if (xmas) View.VISIBLE else View.GONE)
        if (xmas) v.setImageViewBitmap(R.id.widget_snow, snow())
        v.setViewVisibility(R.id.widget_tree, if (xmas) View.VISIBLE else View.GONE)
        v.setTextColor(R.id.widget_title, Color.parseColor(if (xmas) "#CFE0D3" else "#7B7266"))
        v.setTextColor(R.id.widget_percent, Color.parseColor(if (xmas) "#F4C95D" else "#A8552B"))
        v.setTextColor(R.id.widget_line, Color.parseColor(if (xmas) "#FFF8EE" else "#3B3129"))
        v.setViewVisibility(R.id.widget_shop, if (xmas) View.VISIBLE else View.GONE)
        if (xmasLeft != null) v.setTextViewText(R.id.widget_shop, if (xmasLeft <= 0) "크리스마스 상점 오늘 마감" else "크리스마스 상점 D-$xmasLeft")
        val bar = if (xmas) R.id.widget_progress_xmas else R.id.widget_progress
        v.setViewVisibility(if (xmas) R.id.widget_progress else R.id.widget_progress_xmas, View.GONE)

        if (!d.getBoolean("signedIn", false)) {
            v.setTextViewText(R.id.widget_title, "하루살이")
            v.setTextViewText(R.id.widget_percent, "")
            v.setViewVisibility(bar, View.GONE)
            v.setTextViewText(R.id.widget_line, "앱에서 오늘을 시작해요")
            return v
        }
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.KOREA).format(Date())
        // 자정을 넘겼는데 앱을 아직 안 열었으면 새 하루로 보여 준다
        val fresh = d.getString("date", null) == today
        val done = if (fresh) d.int("done") else 0
        val total = if (fresh) d.int("total") else 0
        val pct = if (total == 0) 0 else done * 100 / total
        v.setTextViewText(R.id.widget_title, "${d.getString("name", "나")}의 오늘")
        v.setTextViewText(R.id.widget_percent, if (fresh && total > 0) "$pct%" else "")
        v.setViewVisibility(bar, if (fresh && total > 0) View.VISIBLE else View.GONE)
        v.setProgressBar(bar, 100, pct, false)
        v.setTextViewText(R.id.widget_line, if (fresh) d.getString("line", "") else "새 하루가 시작됐어요")
        return v
    }
}
