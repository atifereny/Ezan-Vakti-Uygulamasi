package com.example.application

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetProvider

/** Koyu tema ana ekran widget'ı; çizim ve zamanlama WidgetRenderer'da. */
class PrayerWidgetDark : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { id ->
            val minWidth = appWidgetManager.getAppWidgetOptions(id)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            WidgetRenderer.render(context, appWidgetManager, id, true, minWidth)
        }
        WidgetRenderer.scheduleNext(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        val minWidth = newOptions.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        WidgetRenderer.render(context, appWidgetManager, appWidgetId, true, minWidth)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        WidgetRenderer.scheduleNext(context)
    }
}
