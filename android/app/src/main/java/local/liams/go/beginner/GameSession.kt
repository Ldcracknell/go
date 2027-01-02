package local.liams.go.beginner

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.util.concurrent.Executor
import local.liams.go.beginner.ai.GoOpponent
import local.liams.go.beginner.engine.BoardSnapshot
import local.liams.go.beginner.engine.GoBoard
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.PlayResult
import local.liams.go.beginner.engine.Point
import local.liams.go.beginner.engine.Stone

/**
 * One game on screen: turn handling, the AI opponent, and read-only move history.
 * Without an [opponent], two players share the phone. Against one, the human plays Black.
 * A [game] already in progress carries on from where it was, including the AI's turn.
 * Use from the main thread. AI work runs on [aiExecutor] and returns through [mainExecutor].
 */
class GameSession(
    game: GoGame,
    private val opponent: GoOpponent?,
    private val aiExecutor: Executor,
    private val mainExecutor: Executor,
    private val onGameChange: (GoGame) -> Unit = {},
) {
    /** Replaced with a fresh copy on every change, which is what makes the UI update. */
    var game by mutableStateOf(game)
        private set
    private var aiThinking by mutableStateOf(false)
    var aiFailure by mutableStateOf<String?>(null)
        private set
    private var viewedMoveIndex by mutableStateOf<Int?>(null)

    @Volatile
    private var isCancelled = false

    init {
        opponent?.let { ai ->
            aiExecutor.execute {
                // A failure here comes up again, and is reported, when the AI has to move.
                if (!isCancelled) runCatching { ai.startGame(game.size) }
            }
            requestAIMoveIfNeeded()
        }
    }

    val isTwoPlayers: Boolean get() = opponent == null
    val opponentLabel: String? get() = opponent?.displayName

    val latestMoveIndex: Int get() = game.snapshots.lastIndex
    val displayedMoveIndex: Int get() = viewedMoveIndex ?: latestMoveIndex
    val isViewingHistory: Boolean get() = displayedMoveIndex < latestMoveIndex
    val canStepBack: Boolean get() = displayedMoveIndex > 0
    val canStepForward: Boolean get() = isViewingHistory

    private val displayed: BoardSnapshot get() = game.snapshots[displayedMoveIndex]
    val board: GoBoard get() = displayed.board
    val displayedLastPoint: Point? get() = displayed.lastPoint

    val canHumanMove: Boolean
        get() = !isViewingHistory && !game.isOver && !aiThinking &&
            (isTwoPlayers || game.toPlay == Stone.BLACK)

    fun canPass(color: Stone): Boolean = canHumanMove && game.toPlay == color

    fun captures(color: Stone): Int = when (color) {
        Stone.BLACK -> displayed.capturedByBlack
        Stone.WHITE -> displayed.capturedByWhite
        Stone.EMPTY -> 0
    }

    /** Status line for a game against the AI. */
    val status: String
        get() = when {
            isViewingHistory -> historyStatus()
            game.isOver -> game.resultText()
            aiFailure != null -> "KataGo failed: $aiFailure"
            opponent != null && game.toPlay == Stone.WHITE -> "${opponent.displayName} to play"
            else -> turnStatus("  ")
        }

    /** Status line on [color]'s side of the board in a two-player game. */
    fun twoPlayerStatus(color: Stone): String = when {
        isViewingHistory -> historyStatus()
        game.isOver -> game.resultText()
        game.toPlay == color -> turnStatus(" · ")
        else -> "${game.toPlay.displayName} to play"
    }

    private fun historyStatus(): String {
        val move = "Move $displayedMoveIndex of $latestMoveIndex"
        val color = displayed.lastMoveColor
        return if (displayed.lastMove == Move.Pass && color != null) "$move  ${color.displayName} passed" else move
    }

    private fun turnStatus(separator: String): String {
        val turn = "${game.toPlay.displayName} to play"
        return if (game.lastMove == Move.Pass) "$turn$separator${game.toPlay.opponent.displayName} passed" else turn
    }

    fun stepBack() {
        if (canStepBack) viewedMoveIndex = displayedMoveIndex - 1
    }

    fun stepForward() {
        if (canStepForward) viewedMoveIndex = (displayedMoveIndex + 1).takeIf { it < latestMoveIndex }
    }

    fun returnToLatest() {
        viewedMoveIndex = null
    }

    fun tap(point: Point) {
        if (!canHumanMove) return
        val next = game.copy()
        if (next.play(point) is PlayResult.Success) finishTurn(next)
    }

    fun pass() {
        if (!canHumanMove) return
        finishTurn(game.copy().apply { pass() })
    }

    fun pass(color: Stone) {
        if (canPass(color)) pass()
    }

    /** Stops the AI for good. The session ignores any move it is still working on. */
    fun cancel() {
        if (isCancelled) return
        isCancelled = true
        opponent?.cancel()
    }

    private fun finishTurn(next: GoGame) {
        game = next
        viewedMoveIndex = null
        onGameChange(next)
        requestAIMoveIfNeeded()
    }

    private fun requestAIMoveIfNeeded() {
        val ai = opponent ?: return
        if (game.isOver || game.toPlay != Stone.WHITE) return
        val position = game.copy()
        aiThinking = true
        aiExecutor.execute {
            if (isCancelled) return@execute
            val move = runCatching { ai.chooseMove(position) }
            mainExecutor.execute {
                if (!isCancelled) applyAIMove(move)
            }
        }
    }

    private fun applyAIMove(result: Result<Move>) {
        aiThinking = false
        val move = result.getOrElse {
            aiFailure = it.message ?: it.javaClass.simpleName
            return
        }
        val next = game.copy()
        when (move) {
            is Move.Play -> if (next.play(move.point) is PlayResult.Failure) next.pass()
            Move.Pass -> next.pass()
            Move.Resign -> next.resign()
        }
        finishTurn(next)
    }
}
