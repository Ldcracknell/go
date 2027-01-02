package local.liams.go.beginner

import android.content.SharedPreferences
import androidx.core.content.edit
import local.liams.go.beginner.engine.GameEnding
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.PlayResult
import local.liams.go.beginner.engine.Point

/**
 * Keeps the game on screen so it survives the app being closed. Only the moves are stored, and
 * replaying them rebuilds everything else. The board size and opponent are in [MenuMemory].
 */
class GameMemory(private val preferences: SharedPreferences) {
    fun save(game: GoGame) {
        val moves = game.moveHistory.map { it.move } +
            listOfNotNull(Move.Resign.takeIf { game.ending is GameEnding.Resignation })
        preferences.edit { putString(MOVES, moves.joinToString(" ", transform = ::encode)) }
    }

    fun clear() = preferences.edit { remove(MOVES) }

    /** The saved game, or null if there is none or it does not replay as a legal game. */
    fun load(size: Int): GoGame? {
        val moves = preferences.getString(MOVES, null) ?: return null
        return replay(size, moves) ?: run {
            clear()
            null
        }
    }

    private fun replay(size: Int, moves: String): GoGame? {
        val game = GoGame(size)
        for (text in moves.split(" ").filter(String::isNotEmpty)) {
            if (game.isOver) return null
            when (text) {
                PASS -> game.pass()
                RESIGN -> game.resign()
                else -> if (game.play(decodePoint(text) ?: return null) is PlayResult.Failure) return null
            }
        }
        return game
    }

    private fun encode(move: Move): String = when (move) {
        is Move.Play -> "${move.point.x},${move.point.y}"
        Move.Pass -> PASS
        Move.Resign -> RESIGN
    }

    private fun decodePoint(text: String): Point? {
        val (x, y) = text.split(",").map { it.toIntOrNull() ?: return null }.takeIf { it.size == 2 } ?: return null
        return Point(x, y)
    }

    private companion object {
        const val MOVES = "game.moves"
        const val PASS = "pass"
        const val RESIGN = "resign"
    }
}
