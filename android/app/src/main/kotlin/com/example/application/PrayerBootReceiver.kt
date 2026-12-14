package com.example.application

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/**
 * Cihaz yeniden başladığında veya uygulama güncellendiğinde, Dart'ın yazdığı gün bazlı
 * önbellekten (prayer_cache_v2) alarmları ve widget yenilemesini yeniden kurar.
 * Flutter motoru gerekmez. Plan, lib/data/services/notification_service.dart'taki
 * scheduleUpcoming ile aynı kimlik şemasını ve metinleri kullanır (30 kimlik/gün):
 * +0..5 vakit, +6..11 erken uyarı, +12..14 kerahat, +15 Cuma selası.
 */
class PrayerBootReceiver : BroadcastReceiver() {

    // lib/domain/kerahat.dart ile aynı tutulmalı
    private val sunriseMin = 45
    private val istiwaMin = 10
    private val sunsetMin = 45

    override fun onReceive(context: Context, intent: Intent) {
        try {
            WidgetRenderer.updateAll(context)
        } catch (_: Exception) {
        }
        try {
            scheduleAlarms(context)
        } catch (_: Exception) {
            // Boot receiver asla crash etmemeli
        }
    }

    private fun scheduleAlarms(context: Context) {
        val days = PrayerData.load(context) ?: return // Önbellek yok; uygulama açılınca kurar
        val prefs = context.getSharedPreferences(PrayerData.FLUTTER_PREFS, Context.MODE_PRIVATE)
        fun bool(k: String) = if (prefs.contains(k)) prefs.getBoolean(k, true) else true
        fun int(k: String, d: Int) = if (prefs.contains(k)) prefs.getLong(k, d.toLong()).toInt() else d

        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val showPi = PendingIntent.getActivity(
            context, 0,
            context.packageManager.getLaunchIntentForPackage(context.packageName) ?: Intent(),
            pendingFlags()
        )
        val nowMs = System.currentTimeMillis()
        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }

        for (offset in 0..30) {
            val date = PrayerData.addDays(today, offset)
            val t = days[PrayerData.key(date)] ?: continue
            if (t.size < 6) continue
            val idBase = 10 + offset * 30

            for (i in 0..5) {
                val name = PrayerData.NAMES[i]
                if (!bool("flutter.notif_enabled_$name")) continue
                val at = PrayerData.epoch(date, t[i])
                if (at > nowMs) {
                    schedule(context, am, showPi, idBase + i,
                        "$name vakti girdi", "Saat ${t[i]} — $name namazı kılınabilir.", at, "prayer_channel")
                }
                if (bool("flutter.notif_early_$name")) {
                    val min = int("flutter.notif_early_min_$name", 15)
                    val early = at - min * 60_000L
                    if (early > nowMs) {
                        schedule(context, am, showPi, idBase + 6 + i,
                            "$name vaktine $min dk kaldı", "$name vakti saat ${t[i]}'de girecek.",
                            early, "prayer_channel")
                    }
                }
            }

            val kerahat = listOf(
                Triple("sunrise", "Güneş doğuşu — Kerahat vakti", PrayerData.epoch(date, t[1])),
                Triple("istiwa", "İstiva — Kerahat vakti", PrayerData.epoch(date, t[2]) - istiwaMin * 60_000L),
                Triple("sunset", "Güneş batışı — Kerahat vakti", PrayerData.epoch(date, t[4]) - sunsetMin * 60_000L),
            )
            kerahat.forEachIndexed { j, (key, title, at) ->
                if (bool("flutter.notif_kerahat_$key") && at > nowMs) {
                    schedule(context, am, showPi, idBase + 12 + j, title, "", at, "kerahat_channel")
                }
            }

            if (date.get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY && bool("flutter.notif_cuma")) {
                val sela = PrayerData.epoch(date, t[2]) - int("flutter.notif_sela_min", 45) * 60_000L
                if (sela > nowMs) {
                    schedule(context, am, showPi, idBase + 15, "Cuma selası",
                        "Cuma namazı saat ${t[2]}.", sela, "prayer_channel")
                }
            }
        }
    }

    private fun schedule(
        context: Context, am: AlarmManager, showPi: PendingIntent,
        id: Int, title: String, body: String,
        epochMillis: Long, channelId: String,
    ) {
        val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
            putExtra("id",        id)
            putExtra("title",     title)
            putExtra("body",      body)
            putExtra("channelId", channelId)
        }
        val pi = PendingIntent.getBroadcast(context, id, intent, pendingFlags())
        am.setAlarmClock(AlarmManager.AlarmClockInfo(epochMillis, showPi), pi)
    }

    private fun pendingFlags() =
        PendingIntent.FLAG_UPDATE_CURRENT or
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
}
