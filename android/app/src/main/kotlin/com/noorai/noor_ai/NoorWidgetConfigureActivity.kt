package com.noorai.noor_ai

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.EditText
import android.widget.RadioGroup
import android.widget.Toast

/**
 * Per-widget setup shown by the launcher when a Noor widget is added, and on
 * reconfigure: verse mode, theme and text size are stored in the widget
 * preferences under widget_<id>_* keys and applied by [NoorWidgetProvider].
 */
class NoorWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Cancelling (or backing out) must leave the home screen untouched.
        setResult(RESULT_CANCELED)
        appWidgetId = intent?.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        setContentView(R.layout.noor_widget_configure)
        title = getString(R.string.widget_configure_title)

        val prefs = NoorWidgetProvider.prefs(this)
        val modeGroup = findViewById<RadioGroup>(R.id.widget_mode_group)
        val themeGroup = findViewById<RadioGroup>(R.id.widget_theme_group)
        val sizeGroup = findViewById<RadioGroup>(R.id.widget_size_group)
        val surahInput = findViewById<EditText>(R.id.widget_surah_input)
        val ayahInput = findViewById<EditText>(R.id.widget_ayah_input)

        // Restore the saved choices when this widget is reconfigured.
        val verseMode = prefs.getString(
            NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.MODE),
            null,
        ) == NoorWidgetProvider.MODE_VERSE
        modeGroup.check(if (verseMode) R.id.widget_mode_specific else R.id.widget_mode_daily)
        val surah = prefs.getInt(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.SURAH), 0)
        val ayah = prefs.getInt(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.AYAH), 0)
        surahInput.setText(if (surah > 0) surah.toString() else "")
        ayahInput.setText(if (ayah > 0) ayah.toString() else "")
        when (prefs.getString(
            NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.THEME),
            NoorWidgetProvider.THEME_PARCHMENT,
        )) {
            NoorWidgetProvider.THEME_MIDNIGHT -> themeGroup.check(R.id.widget_theme_midnight)
            NoorWidgetProvider.THEME_GOLD -> themeGroup.check(R.id.widget_theme_gold)
            else -> themeGroup.check(R.id.widget_theme_parchment)
        }
        when (prefs.getString(
            NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.SIZE),
            NoorWidgetProvider.SIZE_MEDIUM,
        )) {
            NoorWidgetProvider.SIZE_SMALL -> sizeGroup.check(R.id.widget_size_small)
            NoorWidgetProvider.SIZE_LARGE -> sizeGroup.check(R.id.widget_size_large)
            else -> sizeGroup.check(R.id.widget_size_medium)
        }

        fun updateInputs() {
            val specific = modeGroup.checkedRadioButtonId == R.id.widget_mode_specific
            surahInput.isEnabled = specific
            ayahInput.isEnabled = specific
        }
        modeGroup.setOnCheckedChangeListener { _, _ -> updateInputs() }
        updateInputs()

        findViewById<Button>(R.id.widget_cancel_button).setOnClickListener { finish() }
        findViewById<Button>(R.id.widget_save_button).setOnClickListener {
            val specific = modeGroup.checkedRadioButtonId == R.id.widget_mode_specific
            var chosenSurah = 0
            var chosenAyah = 0
            if (specific) {
                chosenSurah = surahInput.text.toString().trim().toIntOrNull() ?: 0
                chosenAyah = ayahInput.text.toString().trim().toIntOrNull() ?: 0
                if (chosenSurah !in 1..114 || chosenAyah !in 1..286) {
                    Toast.makeText(
                        this,
                        R.string.widget_configure_invalid_verse,
                        Toast.LENGTH_SHORT,
                    ).show()
                    return@setOnClickListener
                }
            }
            val theme = when (themeGroup.checkedRadioButtonId) {
                R.id.widget_theme_midnight -> NoorWidgetProvider.THEME_MIDNIGHT
                R.id.widget_theme_gold -> NoorWidgetProvider.THEME_GOLD
                else -> NoorWidgetProvider.THEME_PARCHMENT
            }
            val size = when (sizeGroup.checkedRadioButtonId) {
                R.id.widget_size_small -> NoorWidgetProvider.SIZE_SMALL
                R.id.widget_size_large -> NoorWidgetProvider.SIZE_LARGE
                else -> NoorWidgetProvider.SIZE_MEDIUM
            }
            prefs.edit()
                .putString(
                    NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.MODE),
                    if (specific) NoorWidgetProvider.MODE_VERSE else NoorWidgetProvider.MODE_DAILY,
                )
                .putInt(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.SURAH), chosenSurah)
                .putInt(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.AYAH), chosenAyah)
                .putString(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.THEME), theme)
                .putString(NoorWidgetProvider.settingKey(appWidgetId, NoorWidgetProvider.SIZE), size)
                .apply()
            AppWidgetManager.getInstance(this)
                .updateAppWidget(appWidgetId, NoorWidgetProvider.buildViews(this, appWidgetId))
            setResult(
                RESULT_OK,
                Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId),
            )
            finish()
        }
    }
}
