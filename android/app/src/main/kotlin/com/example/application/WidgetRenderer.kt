package com.example.application

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.view.View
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
    private val DATIVES = mapOf(
        "İmsak" to "İmsak'a", "Güneş" to "Güneş'e", "Öğle" to "Öğle'ye",
        "İkindi" to "İkindi'ye", "Akşam" to "Akşam'a", "Yatsı" to "Yatsı'ya",
    )

    fun updateAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        for ((cls, dark) in listOf(PrayerWidget::class.java to false, PrayerWidgetDark::class.java to true)) {
            for (id in mgr.getAppWidgetIds(ComponentName(context, cls))) {
                val minWidth = mgr.getAppWidgetOptions(id)
                    .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
                render(context, mgr, id, dark, minWidth)
            }
        }
        try {
            PersistentNotification.refresh(context)
        } catch (_: Exception) {
            // Kalıcı bildirim yenilemesi widget'ı etkilemesin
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
        var targetMs = 0L
        var targetName = ""
        if (valid) {
            val ni = (0..5).firstOrNull { PrayerData.minutes(today[it]) > nowMin }
            if (ni != null) {
                nextText = "Sonraki: ${PrayerData.NAMES[ni]}  ${today[ni]}"
                targetMs = PrayerData.epoch(now, today[ni])
                targetName = PrayerData.NAMES[ni]
            } else {
                val tomorrowCal = PrayerData.addDays(now, 1)
                val tomorrow = cache?.get(PrayerData.key(tomorrowCal))
                if (tomorrow != null) {
                    nextText = "Sonraki: İmsak  ${tomorrow[0]}"
                    targetMs = PrayerData.epoch(tomorrowCal, tomorrow[0])
                    targetName = "İmsak"
                }
            }
        }
        views.setTextViewText(R.id.widget_next, nextText)

        // Üst şerit: "İkindi'ye 1:23:45" geri sayımı (Android kronometresi, uygulama/alarm gerekmez)
        val remaining = targetMs - System.currentTimeMillis()
        if (targetMs > 0 && remaining > 0 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            views.setTextViewText(R.id.widget_countdown_label, DATIVES[targetName] ?: targetName)
            views.setChronometerCountDown(R.id.widget_countdown, true)
            views.setChronometer(R.id.widget_countdown, SystemClock.elapsedRealtime() + remaining, null, true)
            views.setViewVisibility(R.id.widget_countdown, View.VISIBLE)
        } else {
            views.setTextViewText(R.id.widget_countdown_label, "Ezan Vakti")
            views.setViewVisibility(R.id.widget_countdown, View.GONE)
        }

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
        // Widget olmasa da kurulur: kalıcı bildirimi de bu alarm yeniler
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            context, TICK_REQUEST, Intent(context, WidgetTickReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val now = Calendar.getInstance()
        val today = PrayerData.load(context)?.get(PrayerData.key(now))
        val nowMs = System.currentTimeMillis()
        val nextVakit = today?.map { PrayerData.epoch(now, it) }?.filter { it > nowMs }?.minOrNull()
        val midnight = PrayerData.addDays(now, 1).apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        // Vakit anından hemen sonra: dakika dolmuş olur, sayaç sıfırdan sonra eksiye düşmeden yenilenir
        val at = minOf(nextVakit?.plus(300) ?: midnight, midnight)

        try {
            // Vakit anı setAlarmClock ile: Doze ve pil kısıtlamaları geciktiremez, sayaç eksiye düşmez.
            // Gece yarısı tazelemesi saat simgesinde "alarm" görünmesin diye normal tam alarm.
            if (nextVakit != null) am.setAlarmClock(AlarmManager.AlarmClockInfo(at, null), pi)
            else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            else am.setExact(AlarmManager.RTC_WAKEUP, at, pi)
        } catch (_: SecurityException) {
            // Tam alarm izni yoksa yaklaşık zamanlı alarm da yeterli
            am.set(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }
}
