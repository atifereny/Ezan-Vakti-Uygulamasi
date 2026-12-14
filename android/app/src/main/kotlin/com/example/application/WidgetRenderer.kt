package com.example.application

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews
import java.util.Calendar

/**
 * Ana ekran widget'larını (açık + koyu) çizer ve bir sonraki yenilemeyi kendisi kurar.
 *
 * Eskiden widget yalnız uygulamanın bir kez kaydettiği vakitleri gösteriyordu ve yalnız
 * uygulama açılınca yenileniyordu: gün değişince eski günün vakitleri kalıyor, "sonraki vakit"
 * donuyordu. Artık vakitler gün bazlı önbellekten okunur ve her vakitte/gece yarısı yenilenir.
 */
object WidgetRenderer {
    private const val LARGE_WIDTH = 250
    private const val HOME_WIDGET_PREFS = "HomeWidgetPreferences"
    private const val TICK_REQUEST = 7001

    fun updateAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        for ((cls, dark) in listOf(PrayerWidget::class.java to false, PrayerWidgetDark::class.java to true)) {
            for (id in mgr.getAppWidgetIds(ComponentName(context, cls))) {
                val minWidth = mgr.getAppWidgetOptions(id)
                    .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
                render(context, mgr, id, dark, minWidth)
            }
        }
        scheduleNext(context)
    }

    fun render(context: Context, mgr: AppWidgetManager, widgetId: Int, dark: Boolean, minWidth: Int) {
        val layout = when {
            dark && minWidth >= LARGE_WIDTH -> R.layout.prayer_widget_dark_large
            dark -> R.layout.prayer_widget_dark
            minWidth >= LARGE_WIDTH -> R.layout.prayer_widget_large
            else -> R.layout.prayer_widget
        }
        val active = Color.parseColor(if (dark) "#C49A5C" else "#7A5C2E")
        val normal = Color.parseColor(if (dark) "#F5EDD6" else "#2C1A08")

        val legacy = context.getSharedPreferences(HOME_WIDGET_PREFS, Context.MODE_PRIVATE)
        val now = Calendar.getInstance()
        val cache = PrayerData.load(context)
        val today = cache?.get(PrayerData.key(now))
            // Önbellek yoksa uygulamanın eski yöntemle kaydettiği son vakitler (eskimiş olabilir)
            ?: listOf("fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha").map {
                legacy.getString(it, null) ?: "--:--"
            }

        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.widget_city, legacy.getString("city", "—") ?: "—")
        val ids = intArrayOf(
            R.id.widget_fajr, R.id.widget_sunrise, R.id.widget_dhuhr,
            R.id.widget_asr, R.id.widget_maghrib, R.id.widget_isha,
        )
        val valid = today.all { Regex("\\d{1,2}:\\d{2}").matches(it) }
        val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        // Şu anki vakit: saati geçmiş son vakit (imsakten önce: dünün yatsısı)
        val current = if (!valid) -1 else
            (5 downTo 0).firstOrNull { nowMin >= PrayerData.minutes(today[it]) } ?: 5

        for (i in 0..5) {
            views.setTextViewText(ids[i], today[i])
            views.setTextColor(ids[i], if (i == current) active else normal)
        }

        var nextText = ""
        if (valid) {
            val ni = (0..5).firstOrNull { PrayerData.minutes(today[it]) > nowMin }
            nextText = if (ni != null) {
                "Sonraki: ${PrayerData.NAMES[ni]}  ${today[ni]}"
            } else {
                val tomorrow = cache?.get(PrayerData.key(PrayerData.addDays(now, 1)))
                if (tomorrow != null) "Sonraki: İmsak  ${tomorrow[0]}" else ""
            }
        }
        views.setTextViewText(R.id.widget_next, nextText)

        // Yenile butonu: önbellekten yeniden çizer (provider'ın onUpdate'ini tetikler)
        val cls = if (dark) PrayerWidgetDark::class.java else PrayerWidget::class.java
        val refresh = Intent(context, cls).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(widgetId))
        }
        views.setOnClickPendingIntent(
            R.id.widget_refresh,
            PendingIntent.getBroadcast(
                context, widgetId + if (dark) 10000 else 0, refresh,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )

        mgr.updateAppWidget(widgetId, views)
    }

    /** Bir sonraki vakitte (yoksa gece yarısından hemen sonra) widget'ı yeniden çizdirecek alarmı kurar. */
    fun scheduleNext(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val any = listOf(PrayerWidget::class.java, PrayerWidgetDark::class.java)
            .any { mgr.getAppWidgetIds(ComponentName(context, it)).isNotEmpty() }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            context, TICK_REQUEST, Intent(context, WidgetTickReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        if (!any) { am.cancel(pi); return }

        val now = Calendar.getInstance()
        val today = PrayerData.load(context)?.get(PrayerData.key(now))
        val nowMs = System.currentTimeMillis()
        val nextVakit = today?.map { PrayerData.epoch(now, it) }?.filter { it > nowMs }?.minOrNull()
        val midnight = PrayerData.addDays(now, 1).apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        // Vakitten 2 sn sonra: saat dakikası dolmuş olur
        val at = minOf(nextVakit?.plus(2000) ?: midnight, midnight)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            else am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            // Tam alarm izni yoksa yaklaşık zamanlı alarm da yeterli
            am.set(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }
}
