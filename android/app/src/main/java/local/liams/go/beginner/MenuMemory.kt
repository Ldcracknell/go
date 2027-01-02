package local.liams.go.beginner

import android.content.SharedPreferences
import androidx.core.content.edit
import local.liams.go.beginner.ai.HumanRank
import local.liams.go.beginner.ai.OpponentStrength
import local.liams.go.beginner.ai.SearchPreset
import local.liams.go.beginner.ai.SearchSettings
import local.liams.go.beginner.ai.StrengthStyle

/** Full setup menu state, persisted across launches. */
data class MenuSelection(
    val twoPlayers: Boolean = false,
    val style: StrengthStyle = StrengthStyle.HUMAN_RANK,
    val humanRank: HumanRank = HumanRank.default,
    val preAZRank: HumanRank = HumanRank.default,
    val proYear: Int = OpponentStrength.PRO_YEARS.last,
    val search: SearchSettings = SearchPreset.KYU_12.settings,
    val boardSize: Int = 9,
) {
    val strength: OpponentStrength
        get() = when (style) {
            StrengthStyle.HUMAN_RANK -> OpponentStrength.Rank(humanRank)
            StrengthStyle.PRE_AZ_RANK -> OpponentStrength.PreAZRank(preAZRank)
            StrengthStyle.PRO_YEAR -> OpponentStrength.ProYear(proYear)
            StrengthStyle.VISITS_AND_RANDOMNESS -> OpponentStrength.Search(search)
        }
}

class MenuMemory(private val preferences: SharedPreferences) {
    fun load(): MenuSelection {
        val fallback = MenuSelection()
        return MenuSelection(
            twoPlayers = preferences.getBoolean(TWO_PLAYERS, fallback.twoPlayers),
            style = preferences.getString(STYLE, null)
                .let { key -> StrengthStyle.entries.firstOrNull { it.key == key } }
                ?: fallback.style,
            humanRank = HumanRank.parse(preferences.getString(HUMAN_RANK, null)) ?: fallback.humanRank,
            preAZRank = HumanRank.parse(preferences.getString(PRE_AZ_RANK, null)) ?: fallback.preAZRank,
            proYear = preferences.getInt(PRO_YEAR, fallback.proYear).coerceIn(OpponentStrength.PRO_YEARS),
            search = SearchSettings.of(
                visits = preferences.getInt(VISITS, fallback.search.visits),
                randomness = preferences.getFloat(RANDOMNESS, fallback.search.randomness.toFloat()).toDouble(),
                timeLimit = preferences.getFloat(TIME_LIMIT, fallback.search.timeLimit.toFloat()).toDouble(),
            ),
            boardSize = if (preferences.getInt(BOARD_SIZE, fallback.boardSize) == 19) 19 else 9,
        )
    }

    fun save(selection: MenuSelection) = preferences.edit {
        putBoolean(TWO_PLAYERS, selection.twoPlayers)
        putString(STYLE, selection.style.key)
        putString(HUMAN_RANK, selection.humanRank.label)
        putString(PRE_AZ_RANK, selection.preAZRank.label)
        putInt(PRO_YEAR, selection.proYear)
        putInt(VISITS, selection.search.visits)
        putFloat(RANDOMNESS, selection.search.randomness.toFloat())
        putFloat(TIME_LIMIT, selection.search.timeLimit.toFloat())
        putInt(BOARD_SIZE, selection.boardSize)
    }

    private companion object {
        const val TWO_PLAYERS = "menu.twoPlayers"
        const val STYLE = "menu.strengthStyle"
        const val HUMAN_RANK = "menu.humanRank"
        const val PRE_AZ_RANK = "menu.preAZRank"
        const val PRO_YEAR = "menu.proYear"
        const val VISITS = "menu.searchVisits"
        const val RANDOMNESS = "menu.searchRandomness"
        const val TIME_LIMIT = "menu.searchTimeLimit"
        const val BOARD_SIZE = "menu.boardSize"
    }
}
