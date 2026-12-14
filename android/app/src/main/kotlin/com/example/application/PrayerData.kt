package com.example.application

import android.content.Context
import org.json.JSONObject
import java.util.Calendar

/**
 * Dart tarafının yazdığı gün bazlı vakit önbelleğini (shared_preferences "prayer_cache_v2")
 * Flutter motoru olmadan okur. Widget ve yeniden başlatma alarmları buna dayanır; böylece
 * uygulama açılmasa da doğru günün vakitleri bulunur.
 */
object PrayerData {
    const val FLUTTER_PREFS = "FlutterSharedPreferences"
    val NAMES = listOf("İmsak", "Güneş", "Öğle", "İkindi", "Akşam", "Yatsı")

    /** "2026-12-15" → [imsak, güneş, öğle, ikindi, akşam, yatsı] ("HH:mm"). Önbellek yoksa null. */
    fun load(context: Context): Map<String, List<String>>? {
        val raw = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            .getString("flutter.prayer_cache_v2", null) ?: return null
        return try {
            val days = JSONObject(raw).getJSONObject("days")
            val out = HashMap<String, List<String>>(days.length())
            for (k in days.keys()) {
                val a = days.getJSONArray(k)
                out[k] = List(a.length()) { a.getString(it) }
            }
            out
        } catch (_: Exception) {
            null
        }
    }

    fun key(cal: Calendar): String =
        "%04d-%02d-%02d".format(
            cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH)
        )

    fun minutes(t: String): Int {
        val p = t.split(":")
        return p[0].toInt() * 60 + p[1].toInt()
    }

    fun epoch(cal: Calendar, t: String): Long {
        val p = t.split(":")
        return (cal.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, p[0].toInt())
            set(Calendar.MINUTE, p[1].toInt())
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    fun addDays(cal: Calendar, n: Int): Calendar =
        (cal.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, n) }
}
