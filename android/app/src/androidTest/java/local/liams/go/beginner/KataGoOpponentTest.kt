package local.liams.go.beginner

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import local.liams.go.beginner.ai.HumanRank
import local.liams.go.beginner.ai.KataGoOpponent
import local.liams.go.beginner.ai.KataGoRuntime
import local.liams.go.beginner.ai.OpponentStrength
import local.liams.go.beginner.ai.SearchPreset
import local.liams.go.beginner.ai.SearchSettings
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.Point
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Runs the real engine through the packaged models and JNI. */
@RunWith(AndroidJUnit4::class)
class KataGoOpponentTest {
    private fun rank(label: String) = HumanRank.parse(label)!!

    private val strengths = listOf(
        OpponentStrength.Search(SearchPreset.KYU_12.settings),
        OpponentStrength.Search(SearchPreset.DAN_1.settings),
        OpponentStrength.Search(SearchSettings.of(100, 0.0, 3.0)),
        OpponentStrength.Rank(rank("20k")),
        OpponentStrength.Rank(rank("9d")),
        OpponentStrength.PreAZRank(rank("1d")),
        OpponentStrength.ProYear(1850),
        OpponentStrength.ProYear(2023),
    )

    private fun assertReplies(size: Int, vararg moves: Point) {
        for (strength in strengths) {
            val game = GoGame(size)
            for (move in moves) game.play(move)
            val opponent = KataGoOpponent(runtime, strength)
            opponent.startGame(size)
            val reply = opponent.chooseMove(game)
            assertTrue("${strength.displayName} replied $reply", reply is Move.Play && game.isLegal(reply.point))
        }
    }

    @Test
    fun repliesOn9x9() = assertReplies(9, Point(4, 4))

    @Test
    fun repliesOn19x19() = assertReplies(19, Point(3, 3), Point(15, 15), Point(15, 3))

    private companion object {
        // Shared across tests so each @Test does not leak another ~100 MB native engine instance.
        val runtime by lazy {
            KataGoRuntime(InstrumentationRegistry.getInstrumentation().targetContext)
        }
    }
}
