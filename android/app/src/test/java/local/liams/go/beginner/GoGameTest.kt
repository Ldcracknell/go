package local.liams.go.beginner

import local.liams.go.beginner.engine.GameEnding
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.PlayError
import local.liams.go.beginner.engine.PlayResult
import local.liams.go.beginner.engine.Point
import local.liams.go.beginner.engine.Stone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Rules tests, covering the same cases as Tools/RulesTests.swift and a few more. */
class GoGameTest {
    private fun game(vararg moves: Pair<Int, Int>, komi: Double = 0.0) = GoGame(9, komi).apply {
        for ((x, y) in moves) assertTrue("($x,$y) is legal", play(Point(x, y)) is PlayResult.Success)
    }

    @Test
    fun capturesSingleStone() {
        val game = game(1 to 0, 0 to 0, 0 to 1)
        assertEquals(Stone.EMPTY, game.board[Point(0, 0)])
        assertEquals(1, game.capturedByBlack)
        assertEquals(0, game.capturedByWhite)
        assertEquals(3, game.moveHistory.size)
    }

    @Test
    fun rejectsSuicide() {
        val game = game(1 to 0, 8 to 8, 0 to 1)
        assertEquals(PlayResult.Failure(PlayError.SUICIDE), game.play(Point(0, 0)))
        assertEquals(Stone.EMPTY, game.board[Point(0, 0)])
        assertEquals(3, game.moveCount)
    }

    @Test
    fun rejectsOccupiedAndOffBoardPoints() {
        val game = game(4 to 4)
        assertEquals(PlayResult.Failure(PlayError.OCCUPIED), game.play(Point(4, 4)))
        assertEquals(PlayResult.Failure(PlayError.OUT_OF_BOUNDS), game.play(Point(9, 0)))
        assertEquals(PlayResult.Failure(PlayError.OUT_OF_BOUNDS), game.play(Point(0, -1)))
    }

    private fun koGame() =
        game(1 to 2, 2 to 2, 2 to 1, 3 to 1, 2 to 3, 3 to 3, 8 to 0, 4 to 2, 3 to 2)

    @Test
    fun rejectsImmediateKoRecapture() {
        val game = koGame()
        assertEquals(Stone.EMPTY, game.board[Point(2, 2)])
        assertEquals(PlayResult.Failure(PlayError.KO), game.play(Point(2, 2)))
        assertEquals(Stone.BLACK, game.board[Point(3, 2)])
    }

    @Test
    fun allowsKoRecaptureAfterExchange() {
        val game = koGame()
        game.play(Point(8, 8))
        game.play(Point(8, 7))
        assertEquals(PlayResult.Success(1), game.play(Point(2, 2)))
    }

    @Test
    fun rejectsRepeatingAnOlderPosition() {
        // Black sends two stones and White captures both, so the simple ko rule does not apply.
        // Taking White's stone back would recreate the board from before.
        val game = game(1 to 0, 0 to 1, 2 to 1, 1 to 1, 3 to 0, 8 to 8, 0 to 0, 2 to 0)
        assertEquals(2, game.capturedByWhite)
        assertEquals(PlayResult.Failure(PlayError.SUPERKO), game.play(Point(1, 0)))
    }

    @Test
    fun captureWithoutInitialLibertyIsLegal() {
        val game = game(1 to 0, 2 to 0, 0 to 1, 0 to 2, 8 to 8, 1 to 1, 8 to 7)
        assertEquals(PlayResult.Success(2), game.play(Point(0, 0)))
        assertEquals(Stone.WHITE, game.board[Point(0, 0)])
        assertEquals(Stone.EMPTY, game.board[Point(1, 0)])
        assertEquals(Stone.EMPTY, game.board[Point(0, 1)])
        assertEquals(2, game.capturedByWhite)
    }

    @Test
    fun twoPassesScoreTheGame() {
        val game = game(2 to 2, komi = 7.5)
        game.pass()
        assertFalse(game.isOver)
        game.pass()
        assertEquals(GameEnding.TwoPasses, game.ending)
        assertEquals("Black 81, White 7.5. Black wins by 73.5.", game.resultText())
        assertEquals(PlayResult.Failure(PlayError.GAME_OVER), game.play(Point(0, 0)))
    }

    @Test
    fun sharedEmptyPointsScoreForNobody() {
        val game = game(2 to 2, 6 to 6, komi = 7.5)
        game.pass()
        game.pass()
        assertEquals("White 8.5, Black 1. White wins by 7.5.", game.resultText())
    }

    @Test
    fun resignationNamesTheWinner() {
        val game = game(2 to 2)
        game.resign()
        assertEquals("White resigned. Black wins.", game.resultText())
        assertEquals(Move.Resign, game.lastMove)
        assertNull(game.score)
    }

    @Test
    fun copiesAreIndependent() {
        val original = koGame()
        val copy = original.copy()
        copy.play(Point(8, 8))
        assertEquals(9, original.moveCount)
        assertEquals(Stone.EMPTY, original.board[Point(8, 8)])
        assertEquals(Stone.WHITE, original.toPlay)
        assertEquals(PlayResult.Failure(PlayError.KO), original.copy().play(Point(2, 2)))
    }
}
