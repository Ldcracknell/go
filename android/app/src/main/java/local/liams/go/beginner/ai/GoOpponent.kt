package local.liams.go.beginner.ai

import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move

/** A local Go opponent. Everything except [cancel] may block, so call it off the main thread. */
interface GoOpponent {
    val displayName: String

    /** Loads what the opponent needs and clears any state from an earlier game. */
    fun startGame(boardSize: Int)

    fun cancel()

    /** Throws if the opponent cannot produce a move. */
    fun chooseMove(game: GoGame): Move
}
