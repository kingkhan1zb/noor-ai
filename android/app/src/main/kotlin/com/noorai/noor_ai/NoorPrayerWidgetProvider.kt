package com.noorai.noor_ai

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/**
 * "Next prayer" home-screen widget.
 *
 * The Flutter app publishes the next prayer through SharedPreferences
 * (see `WorshipController`); this provider reads the same file the
 * shared_preferences plugin uses: "FlutterSharedPreferences" with every key
 * prefixed by "flutter.".
 */
class NoorPrayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, buildViews(context))
        }
    }

    private fun buildViews(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.noor_prayer_widget)
        val prefs = context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)
        val urdu = NoorWidgetProvider.isUrduLocale(context)

        val name = prefs.getString(KEY_PREFIX + "noor_next_prayer_name", null)
        val time = prefs.getString(KEY_PREFIX + "noor_next_prayer_time", null)
        val date = prefs.getString(KEY_PREFIX + "noor_next_prayer_date", null)
        val hijri = prefs.getString(KEY_PREFIX + "noor_hijri_date", null)

        views.setTextViewText(
            R.id.prayer_widget_name,
            name?.let { if (urdu) urduPrayerName(it) else it }
                ?: context.getString(R.string.app_widget_name),
        )
        views.setTextViewText(R.id.prayer_widget_time, time ?: "--:--")
        if (date.isNullOrBlank()) {
            views.setViewVisibility(R.id.prayer_widget_date, View.GONE)
        } else {
            views.setTextViewText(R.id.prayer_widget_date, date)
        }
        views.setTextViewText(
            R.id.prayer_widget_hijri,
            if (!hijri.isNullOrBlank()) hijri else "Open Noor AI",
        )

        val open = Intent(context, MainActivity::class.java)
        val pending = PendingIntent.getActivity(
            context,
            0,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.prayer_widget_root, pending)
        return views
    }

    private fun urduPrayerName(name: String): String = when (name) {
        "Fajr" -> "فجر"
        "Sunrise" -> "طلوعِ آفتاب"
        "Dhuhr" -> "ظہر"
        "Asr" -> "عصر"
        "Maghrib" -> "مغرب"
        "Isha" -> "عشاء"
        else -> name
    }

    private companion object {
        const val PREFS_FILE = "FlutterSharedPreferences"
        const val KEY_PREFIX = "flutter."
    }
}
