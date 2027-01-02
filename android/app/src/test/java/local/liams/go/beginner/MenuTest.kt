package local.liams.go.beginner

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
}
