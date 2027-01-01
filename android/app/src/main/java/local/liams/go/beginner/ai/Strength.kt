package local.liams.go.beginner.ai

import kotlin.math.abs
import kotlin.math.roundToInt

/** All 29 human ranks supported by KataGo's Human SL model (20k through 9d). */
@JvmInline
value class HumanRank private constructor(val label: String) {
    companion object {
        val all: List<HumanRank> =
            (20 downTo 1).map { HumanRank("${it}k") } + (1..9).map { HumanRank("${it}d") }

        val default: HumanRank = HumanRank("12k")

        fun parse(label: String?): HumanRank? = all.firstOrNull { it.label == label }
    }
}

/** High-level strength mode chosen in the setup menu. [key] is the persisted value. */
enum class StrengthStyle(val key: String, val displayName: String) {
    HUMAN_RANK("humanRank", "Human rank"),
    PRE_AZ_RANK("preAZRank", "Pre-AlphaZero rank"),
    PRO_YEAR("proYear", "Pro year"),
    VISITS_AND_RANDOMNESS("visitsAndRandomness", "Visits & randomness"),
}

/** Quick-fill presets for Visits & randomness mode. They do not restrict the sliders. */
enum class SearchPreset(val displayName: String, val settings: SearchSettings) {
    KYU_12("12k", SearchSettings.of(visits = 1, randomness = 1.0, timeLimit = 2.0)),
    KYU_8("8k", SearchSettings.of(visits = 1, randomness = 0.70, timeLimit = 2.0)),
    KYU_4("4k", SearchSettings.of(visits = 8, randomness = 0.45, timeLimit = 2.0)),
    DAN_1("1d", SearchSettings.of(visits = 48, randomness = 0.10, timeLimit = 2.0)),
}

/** Adjustable KataGo search strength. Create with [of], which clamps and snaps the values. */
@ConsistentCopyVisibility
data class SearchSettings private constructor(
    val visits: Int,
    val randomness: Double,
    val timeLimit: Double,
) {
    val randomnessPercent: Int get() = (randomness * 100).roundToInt()

    val matchingPreset: SearchPreset?
        get() = SearchPreset.entries.firstOrNull {
            visits == it.settings.visits &&
                abs(randomness - it.settings.randomness) < 0.001 &&
                abs(timeLimit - it.settings.timeLimit) < 0.001
        }

    fun with(
        visits: Int = this.visits,
        randomness: Double = this.randomness,
        timeLimit: Double = this.timeLimit,
    ): SearchSettings = of(visits, randomness, timeLimit)

    companion object {
        val VISITS = 1..200
        val RANDOMNESS = 0.0..1.0
        val TIME_LIMIT = 0.5..10.0

        /** Randomness snaps to 5% steps and the time limit to half seconds. */
        fun of(visits: Int, randomness: Double, timeLimit: Double) = SearchSettings(
            visits = visits.coerceIn(VISITS),
            randomness = (randomness.coerceIn(RANDOMNESS) * 20).roundToInt() / 20.0,
            timeLimit = (timeLimit.coerceIn(TIME_LIMIT) * 2).roundToInt() / 2.0,
        )
    }
}

/** Concrete KataGo opponent configuration chosen on the setup menu. */
sealed interface OpponentStrength {
    val displayName: String

    /** Plays like a human by using KataGo's larger Human SL network. */
    sealed interface Human : OpponentStrength {
        /** Exact KataGo `humanSLProfile` identifier. */
        val profile: String
    }

    data class Rank(val rank: HumanRank) : Human {
        override val displayName get() = rank.label
        override val profile get() = "rank_${rank.label}"
    }

    data class PreAZRank(val rank: HumanRank) : Human {
        override val displayName get() = "pre-AZ ${rank.label}"
        override val profile get() = "preaz_${rank.label}"
    }

    data class ProYear(val year: Int) : Human {
        override val displayName get() = "Pro $year"
        override val profile get() = "proyear_${year.coerceIn(PRO_YEARS)}"
    }

    data class Search(val settings: SearchSettings) : OpponentStrength {
        override val displayName
            get() = settings.matchingPreset?.displayName
                ?: "${settings.visits}v · ${settings.randomnessPercent}%"
    }

    companion object {
        val PRO_YEARS = 1800..2023
    }
}
