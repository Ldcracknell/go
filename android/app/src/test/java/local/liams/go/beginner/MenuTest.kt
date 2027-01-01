package local.liams.go.beginner

import android.content.SharedPreferences
import local.liams.go.beginner.ai.HumanRank
import local.liams.go.beginner.ai.OpponentStrength
import local.liams.go.beginner.ai.SearchPreset
import local.liams.go.beginner.ai.SearchSettings
import local.liams.go.beginner.ai.StrengthStyle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MenuTest {
    @Test
    fun strengthCatalog() {
        assertEquals(29, HumanRank.all.size)
        assertEquals("20k", HumanRank.all.first().label)
        assertEquals("9d", HumanRank.all.last().label)
        assertEquals(224, OpponentStrength.PRO_YEARS.count())
    }

    @Test
    fun profilesAndLabels() {
        val rank = HumanRank.parse("3d")!!
        assertEquals("rank_3d", OpponentStrength.Rank(rank).profile)
        assertEquals("preaz_3d", OpponentStrength.PreAZRank(rank).profile)
        assertEquals("pre-AZ 3d", OpponentStrength.PreAZRank(rank).displayName)
        assertEquals("proyear_1850", OpponentStrength.ProYear(1850).profile)
        assertEquals("1d", OpponentStrength.Search(SearchPreset.DAN_1.settings).displayName)
        assertEquals("25v · 35%", OpponentStrength.Search(SearchSettings.of(25, 0.35, 1.5)).displayName)
    }

    @Test
    fun searchSettingsClampAndSnap() {
        assertEquals(SearchSettings.of(200, 1.0, 10.0), SearchSettings.of(999, 4.0, 60.0))
        assertEquals(SearchSettings.of(1, 0.0, 0.5), SearchSettings.of(0, -1.0, 0.0))
        assertEquals(SearchSettings.of(5, 0.35, 2.5), SearchSettings.of(5, 0.36, 2.4))
        for (preset in SearchPreset.entries) assertEquals(preset, preset.settings.matchingPreset)
        assertNull(SearchSettings.of(2, 1.0, 2.0).matchingPreset)
    }

    @Test
    fun menuMemoryRoundTrip() {
        val memory = MenuMemory(FakePreferences())
        assertEquals(MenuSelection(), memory.load())

        for (step in 0..20) {
            val saved = MenuSelection(
                twoPlayers = step % 2 == 0,
                style = StrengthStyle.entries[step % 4],
                humanRank = HumanRank.parse("5k")!!,
                preAZRank = HumanRank.parse("3d")!!,
                proYear = 1850,
                search = SearchSettings.of(120, step / 20.0, step / 2.0),
                boardSize = 19,
            )
            memory.save(saved)
            assertEquals(saved, memory.load())
        }
    }

    private class FakePreferences : SharedPreferences, SharedPreferences.Editor {
        private val values = mutableMapOf<String, Any?>()

        @Suppress("UNCHECKED_CAST")
        private fun <T> read(key: String, fallback: T): T = if (key in values) values[key] as T else fallback
        private fun write(key: String, value: Any?) = apply { values[key] = value }

        override fun getAll() = values
        override fun getString(key: String, fallback: String?) = read(key, fallback)
        override fun getStringSet(key: String, fallback: MutableSet<String>?) = read(key, fallback)
        override fun getInt(key: String, fallback: Int) = read(key, fallback)
        override fun getLong(key: String, fallback: Long) = read(key, fallback)
        override fun getFloat(key: String, fallback: Float) = read(key, fallback)
        override fun getBoolean(key: String, fallback: Boolean) = read(key, fallback)
        override fun contains(key: String) = key in values
        override fun edit() = this
        override fun putString(key: String, value: String?) = write(key, value)
        override fun putStringSet(key: String, value: MutableSet<String>?) = write(key, value)
        override fun putInt(key: String, value: Int) = write(key, value)
        override fun putLong(key: String, value: Long) = write(key, value)
        override fun putFloat(key: String, value: Float) = write(key, value)
        override fun putBoolean(key: String, value: Boolean) = write(key, value)
        override fun remove(key: String) = apply { values.remove(key) }
        override fun clear() = apply { values.clear() }
        override fun commit() = true
        override fun apply() = Unit
        override fun registerOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener) = Unit
        override fun unregisterOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener) = Unit
    }
}
