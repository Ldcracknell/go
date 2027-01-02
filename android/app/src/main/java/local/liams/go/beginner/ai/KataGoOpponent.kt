package local.liams.go.beginner.ai

import android.content.Context
import local.liams.go.beginner.engine.GoGame
import local.liams.go.beginner.engine.Move
import local.liams.go.beginner.engine.Point

/**
 * Owner of the in-process KataGo engine, which keeps its networks loaded across games.
 * The larger Human SL model is unpacked and loaded only once a human-style opponent needs it.
 * Call everything except [cancelSearch] from a single background thread.
 */
class KataGoRuntime(context: Context) {
    private val models = ModelStore(context)

    @Volatile
    private var engine = 0L

    fun startGame(boardSize: Int, strength: OpponentStrength) {
        val needHumanModel = strength is OpponentStrength.Human
        val handle = ensureEngine(needHumanModel)
        KataGoNative.prepare(handle, boardSize, needHumanModel)
        KataGoNative.resetGame(handle)
    }

    fun cancelSearch() {
        val handle = engine
        if (handle != 0L) KataGoNative.cancel(handle)
    }

    fun chooseMove(game: GoGame, strength: OpponentStrength): Move {
        if (game.isOver) return Move.Pass

        val human = strength as? OpponentStrength.Human
        val search = (strength as? OpponentStrength.Search)?.settings
        val (kind, x, y) = KataGoNative.chooseMove(
            handle = ensureEngine(needHumanModel = human != null),
            boardSize = game.size,
            komi = game.komi,
            toPlay = game.toPlay.code,
            history = encodeHistory(game),
            maxVisits = search?.visits ?: 0,
            randomness = search?.randomness ?: 0.0,
            maxTimeSeconds = search?.timeLimit ?: 0.0,
            humanProfile = human?.profile,
        )
        return when (kind) {
            KataGoNative.MOVE_PLAY -> Point(x, y).let { if (game.isLegal(it)) Move.Play(it) else Move.Pass }
            KataGoNative.MOVE_PASS -> Move.Pass
            KataGoNative.MOVE_RESIGN -> Move.Resign
            else -> error("Unexpected KataGo move kind $kind.")
        }
    }

    private fun ensureEngine(needHumanModel: Boolean): Long {
        if (needHumanModel) models.unpack(HUMAN_MODEL)
        if (engine == 0L) {
            engine = KataGoNative.create(
                modelPath = models.unpack(MAIN_MODEL).path,
                humanModelPath = models.file(HUMAN_MODEL).path,
                threads = THREADS,
            )
        }
        return engine
    }

    private fun encodeHistory(game: GoGame): IntArray = game.moveHistory.flatMap { (color, move) ->
        when (move) {
            is Move.Play -> listOf(color.code, 0, move.point.x, move.point.y)
            else -> listOf(color.code, 1, -1, -1)
        }
    }.toIntArray()

    private companion object {
        const val MAIN_MODEL = "kata1-b6c96-s175395328-d26788732.txt.gz"
        const val HUMAN_MODEL = "b18c384nbt-humanv0.bin.gz"
        const val THREADS = 2
    }
}

/** Offline Go opponent powered by the embedded KataGo engine (Eigen CPU backend). */
class KataGoOpponent(
    private val runtime: KataGoRuntime,
    private val strength: OpponentStrength,
) : GoOpponent {
    override val displayName: String get() = strength.displayName

    override fun startGame(boardSize: Int) = runtime.startGame(boardSize, strength)

    override fun cancel() = runtime.cancelSearch()

    override fun chooseMove(game: GoGame): Move = runtime.chooseMove(game, strength)
}
