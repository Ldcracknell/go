package local.liams.go.beginner

import java.util.concurrent.Executor
import local.liams.go.beginner.ai.GoOpponent
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.Point
import local.liams.go.beginner.engine.Stone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GameSessionTest {
    /** Holds tasks until the test runs them. */
    private class ManualExecutor : Executor {
        private val tasks = ArrayDeque<Runnable>()
        override fun execute(command: Runnable) = tasks.addLast(command)
        fun run() {
            while (tasks.isNotEmpty()) tasks.removeFirst().run()
        }
    }

    private class FakeOpponent(private val reply: (GoGame) -> Move) : GoOpponent {
        override val displayName = "12k"
        var started = 0
        var cancelled = 0
        var asked = 0
        override fun startGame(boardSize: Int) { started += 1 }
        override fun cancel() { cancelled += 1 }
        override fun chooseMove(game: GoGame): Move {
            asked += 1
            return reply(game)
        }
    }

    private val ai = ManualExecutor()
    private val main = ManualExecutor()

    private fun twoPlayers() = GameSession(GoGame(9), null, ai, main)
    private fun against(opponent: GoOpponent) = GameSession(GoGame(9), opponent, ai, main)

    private fun GameSession.play(vararg moves: Pair<Int, Int>) = moves.forEach { (x, y) -> tap(Point(x, y)) }

    private fun runAI() {
        ai.run()
        main.run()
    }

    @Test
    fun historyIsReadOnlyAndRestoresLivePlay() {
        val session = twoPlayers()
        assertFalse(session.canStepBack || session.canStepForward)
        assertTrue(session.canHumanMove)

        session.play(1 to 2, 2 to 2, 2 to 1, 3 to 1, 2 to 3, 3 to 3, 8 to 0, 4 to 2, 3 to 2)
        assertEquals(9, session.latestMoveIndex)
        assertEquals(1, session.captures(Stone.BLACK))
        assertTrue(session.canStepBack && !session.canStepForward)

        session.stepBack()
        assertTrue(session.isViewingHistory && session.canStepBack && session.canStepForward)
        assertEquals("Move 8 of 9", session.status)
        assertEquals(Stone.WHITE, session.board[Point(2, 2)])
        assertEquals(0, session.captures(Stone.BLACK))
        assertEquals(1, session.game.capturedByBlack)

        session.tap(Point(0, 0))
        session.pass()
        assertEquals(9, session.game.moveCount)

        repeat(20) { session.stepBack() }
        assertEquals(0, session.displayedMoveIndex)
        assertEquals(0, session.board.count(Stone.BLACK) + session.board.count(Stone.WHITE))
        assertNull(session.displayedLastPoint)

        repeat(20) { session.stepForward() }
        assertTrue(!session.isViewingHistory && session.canHumanMove)
        assertEquals(Stone.WHITE, session.game.toPlay)

        session.tap(Point(2, 2))
        assertEquals("ko still applies after reviewing history", 9, session.game.moveCount)

        session.pass()
        session.tap(Point(0, 0))
        session.stepBack()
        assertNull(session.displayedLastPoint)
        assertEquals("Move 10 of 11  White passed", session.status)

        session.stepBack()
        session.returnToLatest()
        assertTrue(!session.isViewingHistory && session.canHumanMove)
        assertEquals(Point(0, 0), session.displayedLastPoint)
        assertEquals(11, session.game.moveCount)
    }

    @Test
    fun eachPlayerPassesOnlyOnTheirOwnTurn() {
        val session = twoPlayers()
        assertTrue(session.isTwoPlayers)
        assertNull(session.opponentLabel)
        assertTrue(session.canPass(Stone.BLACK) && !session.canPass(Stone.WHITE))
        session.pass(Stone.WHITE)
        assertEquals(0, session.game.moveCount)

        session.tap(Point(4, 4))
        assertTrue(session.canPass(Stone.WHITE) && !session.canPass(Stone.BLACK))
        session.stepBack()
        assertFalse(session.canPass(Stone.BLACK) || session.canPass(Stone.WHITE))
        assertEquals("Move 0 of 1", session.twoPlayerStatus(Stone.BLACK))
        assertEquals("Move 0 of 1", session.twoPlayerStatus(Stone.WHITE))

        session.stepForward()
        session.pass(Stone.WHITE)
        assertEquals("Black to play · White passed", session.twoPlayerStatus(Stone.BLACK))
        assertEquals("Black to play", session.twoPlayerStatus(Stone.WHITE))
    }

    @Test
    fun aiRepliesAsWhite() {
        val opponent = FakeOpponent { Move.Play(Point(0, 0)) }
        val session = against(opponent)
        runAI()
        assertEquals(1, opponent.started)
        assertEquals("12k", session.opponentLabel)
        assertEquals("Black to play", session.status)

        session.tap(Point(4, 4))
        assertEquals("12k to play", session.status)
        assertFalse(session.canHumanMove)
        session.tap(Point(5, 5))
        assertEquals("taps are ignored while the AI thinks", 1, session.game.moveCount)

        runAI()
        assertEquals(Stone.WHITE, session.board[Point(0, 0)])
        assertTrue(session.canHumanMove)
    }

    @Test
    fun aiPassResignAndIllegalMoves() {
        val passing = against(FakeOpponent { Move.Pass })
        passing.tap(Point(4, 4))
        runAI()
        assertEquals("Black to play  White passed", passing.status)
        passing.pass()
        runAI()
        assertTrue(passing.game.isOver)

        val resigning = against(FakeOpponent { Move.Resign })
        resigning.tap(Point(4, 4))
        runAI()
        assertEquals("White resigned. Black wins.", resigning.status)
        assertFalse(resigning.canHumanMove)

        val illegal = against(FakeOpponent { Move.Play(Point(4, 4)) })
        illegal.tap(Point(4, 4))
        runAI()
        assertEquals(Move.Pass, illegal.game.lastMove)
    }

    @Test
    fun cancelledSessionIgnoresTheAI() {
        val opponent = FakeOpponent { Move.Pass }
        val session = against(opponent)
        session.tap(Point(4, 4))
        session.cancel()
        session.cancel()
        runAI()
        assertEquals(1, opponent.cancelled)
        assertEquals(0, opponent.asked)
        assertEquals(1, session.game.moveCount)

        val late = against(opponent)
        late.tap(Point(4, 4))
        ai.run()
        late.cancel()
        main.run()
        assertEquals(1, late.game.moveCount)
    }

    @Test
    fun aiFailureIsShownInsteadOfPassing() {
        val session = against(FakeOpponent { error("no space left") })
        session.tap(Point(4, 4))
        runAI()
        assertEquals("KataGo failed: no space left", session.status)
        assertEquals(1, session.game.moveCount)
        assertFalse(session.canHumanMove)
        assertTrue(session.canStepBack)
    }

    @Test
    fun resumedGameAsksForTheMoveTheAIStillOwes() {
        val game = GoGame(9).apply { play(Point(4, 4)) }
        val saved = mutableListOf<GoGame>()
        val session = GameSession(game, FakeOpponent { Move.Play(Point(0, 0)) }, ai, main, saved::add)
        assertEquals("12k to play", session.status)
        assertFalse(session.canHumanMove)
        runAI()
        assertEquals(Stone.WHITE, session.board[Point(0, 0)])
        assertEquals("the reply is saved", listOf(2), saved.map { it.moveCount })

        val opponent = FakeOpponent { error("not the AI's turn") }
        val blackToPlay = GameSession(session.game, opponent, ai, main)
        runAI()
        assertEquals(0, opponent.asked)
        assertTrue(blackToPlay.canHumanMove && blackToPlay.canStepBack)
    }
}
