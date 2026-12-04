package com.harusari.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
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

    private fun build(context: Context, d: SharedPreferences): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.haru_widget)
        v.setOnClickPendingIntent(R.id.widget_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))

        val path = d.getString("minimi", null)
        val bmp = path?.let { if (File(it).exists()) BitmapFactory.decodeFile(it) else null }
        if (bmp != null) v.setImageViewBitmap(R.id.widget_minimi, bmp) else v.setImageViewResource(R.id.widget_minimi, R.drawable.widget_minimi_default)

        if (!d.getBoolean("signedIn", false)) {
            v.setTextViewText(R.id.widget_title, "하루살이")
            v.setTextViewText(R.id.widget_percent, "")
            v.setViewVisibility(R.id.widget_progress, View.GONE)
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
        v.setViewVisibility(R.id.widget_progress, if (fresh && total > 0) View.VISIBLE else View.GONE)
        v.setProgressBar(R.id.widget_progress, 100, pct, false)
        v.setTextViewText(R.id.widget_line, if (fresh) d.getString("line", "") else "새 하루가 시작됐어요")
        return v
    }
}
