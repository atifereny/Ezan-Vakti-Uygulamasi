package com.example.application

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Vakit değişiminde / gece yarısında widget'ı yeniler ve sonraki yenilemeyi kurar. */
class WidgetTickReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            WidgetRenderer.updateAll(context)
        } catch (_: Exception) {
            // Yenileme hatası uygulamayı etkilemesin; bir sonraki alarmda tekrar denenir
        }
    }
}
