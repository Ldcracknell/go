package local.liams.go.beginner

import androidx.core.content.edit
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.PlayError
import local.liams.go.beginner.engine.PlayResult
import local.liams.go.beginner.engine.Point
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GameMemoryTest {
    private val preferences = FakePreferences()
    private val memory = GameMemory(preferences)

    private fun reload(game: GoGame): GoGame {
        memory.save(game)
        val loaded = memory.load(game.size)!!
        assertEquals(game.snapshots, loaded.snapshots)
        assertEquals(game.moveHistory, loaded.moveHistory)
        assertEquals(game.toPlay, loaded.toPlay)
        assertEquals(game.ending, loaded.ending)
        assertEquals(game.resultText(), loaded.resultText())
        return loaded
    }

    private fun game(vararg moves: Pair<Int, Int>) = GoGame(9).apply {
        for ((x, y) in moves) assertTrue(play(Point(x, y)) is PlayResult.Success)
    }

    @Test
    fun nothingSavedUntilAGameStarts() {
        assertNull(memory.load(9))
        assertEquals(0, reload(GoGame(19)).moveCount)
        memory.clear()
        assertNull(memory.load(19))
    }

    @Test
    fun restoresCapturesHistoryAndKo() {
        val loaded = reload(game(1 to 2, 2 to 2, 2 to 1, 3 to 1, 2 to 3, 3 to 3, 8 to 0, 4 to 2, 3 to 2))
        assertEquals(1, loaded.capturedByBlack)
        assertEquals(PlayResult.Failure(PlayError.KO), loaded.play(Point(2, 2)))
    }

    @Test
    fun restoresPassesAndFinishedGames() {
        val passed = game(4 to 4).apply { pass() }
        val loaded = reload(passed)
        loaded.pass()
        assertTrue("the earlier pass still counts", loaded.isOver)
        assertTrue(reload(loaded).isOver)
        assertTrue(reload(game(4 to 4).apply { resign() }).isOver)
    }

    @Test
    fun ignoresDamagedGames() {
        for (moves in listOf("4,4 4,4", "9,0", "4", "4,x", "1,2,3", "pass pass 1,1", "resign pass")) {
            preferences.edit { putString("game.moves", moves) }
            assertNull(moves, memory.load(9))
            assertFalse(moves, preferences.contains("game.moves"))
        }
    }
}
