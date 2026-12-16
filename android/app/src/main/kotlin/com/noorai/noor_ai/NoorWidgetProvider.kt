package com.noorai.noor_ai

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.util.JsonReader
import android.util.TypedValue
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Home-screen widget: one Qur'an verse with its meaning.
 *
 * Each widget keeps its own settings in [PREFS_NAME] (verse mode, surah/ayah,
 * theme and text size), written by [NoorWidgetConfigureActivity]. Daily mode
 * rotates through noor_daily_verses.json by day of year; a specific verse is
 * looked up in that same file when present, otherwise it is streamed out of
 * the bundled Flutter asset assets/quran/quran_dataset.json.
 *
 * The full dataset only carries the English meaning, so in Urdu a specific
 * verse falls back to English unless the daily file also has its translation.
 */
class NoorWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, buildViews(context, appWidgetId))
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val editor = prefs(context).edit()
        for (appWidgetId in appWidgetIds) {
            editor.remove(settingKey(appWidgetId, MODE))
                .remove(settingKey(appWidgetId, SURAH))
                .remove(settingKey(appWidgetId, AYAH))
                .remove(settingKey(appWidgetId, THEME))
                .remove(settingKey(appWidgetId, SIZE))
        }
        editor.apply()
    }

    companion object {
        const val PREFS_NAME = "noor_widget_prefs"
        const val MODE = "mode"
        const val SURAH = "surah"
        const val AYAH = "ayah"
        const val THEME = "theme"
        const val SIZE = "size"

        const val MODE_DAILY = "daily"
        const val MODE_VERSE = "verse"
        const val THEME_PARCHMENT = "parchment"
        const val THEME_MIDNIGHT = "midnight"
        const val THEME_GOLD = "gold"
        const val SIZE_SMALL = "small"
        const val SIZE_MEDIUM = "medium"
        const val SIZE_LARGE = "large"

        /** Flutter packages pubspec assets under assets/flutter_assets. */
        private const val DATASET_ASSET = "flutter_assets/assets/quran/quran_dataset.json"
        private const val DAILY_ASSET = "noor_daily_verses.json"

        fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        fun settingKey(appWidgetId: Int, name: String): String = "widget_${appWidgetId}_$name"

        fun buildViews(context: Context, appWidgetId: Int): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.noor_widget)
            val prefs = prefs(context)
            val mode = prefs.getString(settingKey(appWidgetId, MODE), MODE_DAILY)
            val surah = prefs.getInt(settingKey(appWidgetId, SURAH), 0)
            val ayah = prefs.getInt(settingKey(appWidgetId, AYAH), 0)
            val verse = if (mode == MODE_VERSE) {
                specificVerse(context, surah, ayah) ?: dailyVerse(context)
            } else {
                dailyVerse(context)
            }
            val urdu = isUrduLocale(context)
            val translation = if (urdu) {
                val urduText = verse?.optString("translation_ur").orEmpty()
                if (urduText.isEmpty()) verse?.optString("translation").orEmpty() else urduText
            } else {
                verse?.optString("translation").orEmpty()
            }
            views.setTextViewText(R.id.widget_arabic, verse?.optString("arabic").orEmpty())
            views.setTextViewText(R.id.widget_translation, translation)
            views.setTextViewText(R.id.widget_reference, verse?.optString("reference").orEmpty())

            applyTheme(views, prefs.getString(settingKey(appWidgetId, THEME), THEME_PARCHMENT))
            applyTextSize(views, prefs.getString(settingKey(appWidgetId, SIZE), SIZE_MEDIUM))

            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (mode == MODE_VERSE && surah in 1..114 && ayah > 0) {
                    action = Intent.ACTION_VIEW
                    data = Uri.parse("noorai://surah/$surah/$ayah")
                }
            }
            val pending = PendingIntent.getActivity(
                context,
                appWidgetId,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            return views
        }

        private fun applyTheme(views: RemoteViews, theme: String?) {
            // Parchment is the default look: the layout resources already adapt
            // to light/dark mode, so there is nothing to override.
            val palette = when (theme) {
                THEME_MIDNIGHT -> Palette(
                    background = 0xFF0C1714.toInt(),
                    ink = 0xFFF2EDE1.toInt(),
                    muted = 0xFFAEBDB6.toInt(),
                    gold = 0xFFD3AF5E.toInt(),
                    accent = 0xFFE3C77F.toInt(),
                    border = 0x66D3AF5E,
                )
                THEME_GOLD -> Palette(
                    background = 0xFF241C0B.toInt(),
                    ink = 0xFFF9EBC2.toInt(),
                    muted = 0xFFD6C08A.toInt(),
                    gold = 0xFFE7BF57.toInt(),
                    accent = 0xFFF3D98B.toInt(),
                    border = 0x66E7BF57,
                )
                else -> return
            }
            views.setInt(R.id.widget_root, "setBackgroundColor", palette.background)
            views.setTextColor(R.id.widget_title, palette.accent)
            views.setTextColor(R.id.widget_brand, palette.gold)
            views.setTextColor(R.id.widget_arabic, palette.ink)
            views.setTextColor(R.id.widget_translation, palette.muted)
            views.setTextColor(R.id.widget_reference, palette.gold)
            views.setTextColor(R.id.widget_open, palette.muted)
            views.setInt(R.id.widget_divider, "setBackgroundColor", palette.border)
        }

        private fun applyTextSize(views: RemoteViews, size: String?) {
            val sizes = when (size) {
                SIZE_SMALL -> TextSizes(arabic = 15f, translation = 10f, reference = 9f, title = 14f)
                SIZE_LARGE -> TextSizes(arabic = 21f, translation = 14f, reference = 13f, title = 17f)
                else -> TextSizes(arabic = 17f, translation = 12f, reference = 11f, title = 15f)
            }
            views.setTextViewTextSize(R.id.widget_arabic, TypedValue.COMPLEX_UNIT_SP, sizes.arabic)
            views.setTextViewTextSize(R.id.widget_translation, TypedValue.COMPLEX_UNIT_SP, sizes.translation)
            views.setTextViewTextSize(R.id.widget_reference, TypedValue.COMPLEX_UNIT_SP, sizes.reference)
            views.setTextViewTextSize(R.id.widget_open, TypedValue.COMPLEX_UNIT_SP, sizes.reference)
            views.setTextViewTextSize(R.id.widget_title, TypedValue.COMPLEX_UNIT_SP, sizes.title)
            views.setTextViewTextSize(R.id.widget_brand, TypedValue.COMPLEX_UNIT_SP, sizes.title)
        }

        private fun dailyVerse(context: Context): JSONObject? = try {
            val verses = dailyVerses(context)
            if (verses.length() == 0) {
                null
            } else {
                val day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
                verses.optJSONObject(day % verses.length())
            }
        } catch (_: Exception) {
            null
        }

        private fun dailyVerses(context: Context): JSONArray =
            JSONArray(context.assets.open(DAILY_ASSET).bufferedReader().use { it.readText() })

        /**
         * Looks a verse up in the small daily file first (it also carries the
         * Urdu translation), then streams the full dataset asset.
         */
        private fun specificVerse(context: Context, surah: Int, ayah: Int): JSONObject? {
            if (surah !in 1..114 || ayah < 1) return null
            embeddedVerse(context, surah, ayah)?.let { return it }
            return datasetVerse(context, surah, ayah)
        }

        private fun embeddedVerse(context: Context, surah: Int, ayah: Int): JSONObject? = try {
            val verses = dailyVerses(context)
            val wanted = "$surah:$ayah"
            var match: JSONObject? = null
            for (index in 0 until verses.length()) {
                val verse = verses.optJSONObject(index) ?: continue
                val reference = verse.optString("reference").substringAfter('·').trim()
                if (reference == wanted) {
                    match = verse
                    break
                }
            }
            match
        } catch (_: Exception) {
            null
        }

        /**
         * Streams the ~4 MB Flutter asset so only one verse is held in memory.
         * The read stays well under a second inside an onUpdate broadcast.
         */
        private fun datasetVerse(context: Context, surah: Int, ayah: Int): JSONObject? = try {
            context.assets.open(DATASET_ASSET).use { stream ->
                JsonReader(stream.bufferedReader()).use { reader ->
                    findInDataset(reader, surah, ayah)
                }
            }
        } catch (_: Exception) {
            null
        }

        private fun findInDataset(reader: JsonReader, surah: Int, ayah: Int): JSONObject? {
            val surahNames = HashMap<Int, String>()
            reader.beginObject()
            while (reader.hasNext()) {
                when (reader.nextName()) {
                    "surahs" -> {
                        reader.beginArray()
                        while (reader.hasNext()) {
                            var number = 0
                            var name = ""
                            reader.beginObject()
                            while (reader.hasNext()) {
                                when (reader.nextName()) {
                                    "number" -> number = reader.nextInt()
                                    "englishName" -> name = reader.nextString()
                                    else -> reader.skipValue()
                                }
                            }
                            reader.endObject()
                            if (number > 0) surahNames[number] = name
                        }
                        reader.endArray()
                    }
                    "verses" -> {
                        reader.beginArray()
                        while (reader.hasNext()) {
                            var verseSurah = 0
                            var verseAyah = 0
                            var arabic = ""
                            var translation = ""
                            reader.beginObject()
                            while (reader.hasNext()) {
                                when (reader.nextName()) {
                                    "surahNumber" -> verseSurah = reader.nextInt()
                                    "numberInSurah" -> verseAyah = reader.nextInt()
                                    "arabic" -> arabic = reader.nextString()
                                    "translation" -> translation = reader.nextString()
                                    else -> reader.skipValue()
                                }
                            }
                            reader.endObject()
                            if (verseSurah == surah && verseAyah == ayah) {
                                val name = surahNames[verseSurah] ?: "Surah $verseSurah"
                                return JSONObject()
                                    .put("arabic", arabic)
                                    .put("translation", translation)
                                    .put("reference", "$name · $verseSurah:$verseAyah")
                            }
                        }
                        reader.endArray()
                    }
                    else -> reader.skipValue()
                }
            }
            reader.endObject()
            return null
        }

        /** True when the device UI language is Urdu. */
        @Suppress("DEPRECATION")
        fun isUrduLocale(context: Context): Boolean {
            val configuration = context.resources.configuration
            val language = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                configuration.locales.get(0).language
            } else {
                configuration.locale.language
            }
            return language == "ur"
        }
    }
}

private data class Palette(
    val background: Int,
    val ink: Int,
    val muted: Int,
    val gold: Int,
    val accent: Int,
    val border: Int,
)

private data class TextSizes(
    val arabic: Float,
    val translation: Float,
    val reference: Float,
    val title: Float,
)
