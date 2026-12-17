package com.example.application

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.util.Calendar

/**
 * Kalıcı (bildirim çubuğundaki) vakit bildirimini Flutter'sız yeniler.
 *
 * Dart tarafındaki zamanlayıcı yalnız uygulama işlemi canlıyken çalışır; Android uygulamayı
 * dondurunca vakit girse bile başlık eski kalıyor ve geri sayım eksiye düşüyordu ("-26 dk").
 * Bu yenileme, her vakitte çalışan alarmdan ([WidgetTickReceiver], [PrayerAlarmReceiver]) ve
 * yeniden başlatmadan sonra tetiklenir. Bildirim, Dart'taki showPersistentNotification ile
 * aynı kimlik (1), kanal ve metinleri kullanır; yalnız halen görünen bir bildirimi günceller.
 */
object PersistentNotification {
    private const val ID = 1
    private const val CHANNEL = "persistent_channel"
    private val DATIVES = mapOf(
        "İmsak" to "İmsak'a", "Güneş" to "Güneş'e", "Öğle" to "Öğle'ye",
        "İkindi" to "İkindi'ye", "Akşam" to "Akşam'a", "Yatsı" to "Yatsı'ya",
    )

    fun refresh(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        // Kullanıcı kaldırdıysa / hiç gösterilmediyse yeniden oluşturma
        if (nm.activeNotifications.none { it.id == ID }) return

        val cache = PrayerData.load(context) ?: return
        val now = Calendar.getInstance()
        val t = cache[PrayerData.key(now)] ?: return
        if (t.size < 6) return
        val nowMin = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val m = t.map { PrayerData.minutes(it) }

        val period = when {
            nowMin >= m[5] -> "Yatsı Vakti"
            nowMin >= m[4] -> "Akşam Vakti"
            nowMin >= m[3] -> "İkindi Vakti"
            nowMin >= m[2] -> "Öğle Vakti"
            nowMin >= m[1] -> "Kuşluk"
            nowMin >= m[0] -> "Sabah Vakti"
            else -> "Gece"
        }

        var targetMs = 0L
        var dative: String? = null
        val ni = (0..5).firstOrNull { m[it] > nowMin }
        if (ni != null) {
            targetMs = PrayerData.epoch(now, t[ni])
            dative = DATIVES[PrayerData.NAMES[ni]]
        } else {
            val tomorrowCal = PrayerData.addDays(now, 1)
            val tomorrow = cache[PrayerData.key(tomorrowCal)]
            if (tomorrow != null && tomorrow.isNotEmpty()) {
                targetMs = PrayerData.epoch(tomorrowCal, tomorrow[0])
                dative = "Yarın İmsak'a"
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "Namaz Vakitleri — Kalıcı", NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) }
            )
        }

        val body = "İmsak ${t[0]}  •  Güneş ${t[1]}  •  Öğle ${t[2]}  •  " +
            "İkindi ${t[3]}  •  Akşam ${t[4]}  •  Yatsı ${t[5]}"

        val b = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(if (dative != null) "$period  ·  $dative" else period)
            .setContentText(body)
            .setColor(0xFF7A5C2E.toInt())
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
        if (targetMs > System.currentTimeMillis()) {
            b.setShowWhen(true).setWhen(targetMs).setUsesChronometer(true).setChronometerCountDown(true)
        } else {
            b.setShowWhen(false)
        }

        try {
            NotificationManagerCompat.from(context).notify(ID, b.build())
        } catch (_: SecurityException) {
            // Bildirim izni yoksa sessizce geç
        }
    }
}
