package local.liams.go.beginner.engine

enum class PlayError { GAME_OVER, OCCUPIED, SUICIDE, KO, SUPERKO, OUT_OF_BOUNDS }

sealed interface PlayResult {
    data class Success(val captured: Int) : PlayResult
    data class Failure(val error: PlayError) : PlayResult
}

sealed interface GameEnding {
    data object TwoPasses : GameEnding
    data class Resignation(val winner: Stone) : GameEnding
}

data class MoveRecord(val color: Stone, val move: Move)

data class BoardSnapshot(
    val board: GoBoard,
    val lastPoint: Point? = null,
    val lastMove: Move? = null,
    val lastMoveColor: Stone? = null,
    val capturedByBlack: Int = 0,
    val capturedByWhite: Int = 0,
)

/** Game state and rules: positional superko, no suicide, Chinese area scoring. */
class GoGame private constructor(
    val size: Int,
    val komi: Double,
    private val moves: MutableList<MoveRecord>,
    private val boards: MutableList<BoardSnapshot>,
    private val positions: MutableSet<GoBoard>,
) {
    constructor(size: Int, komi: Double = 7.5) : this(
        size = size,
        komi = komi,
        moves = mutableListOf(),
        boards = mutableListOf(BoardSnapshot(GoBoard(size))),
        positions = mutableSetOf(GoBoard(size)),
    ) {
        require(size == 9 || size == 19) { "Only 9x9 and 19x19 are supported." }
    }

    var toPlay: Stone = Stone.BLACK
        private set
    var ending: GameEnding? = null
        private set
    var score: ScoreResult? = null
        private set
    private var consecutivePasses = 0
    private var koPoint: Point? = null

    /** All moves from the empty board, excluding resignation. */
    val moveHistory: List<MoveRecord> get() = moves

    /** The position before the first move, then after each move. */
    val snapshots: List<BoardSnapshot> get() = boards

    val board: GoBoard get() = boards.last().board
    val lastMove: Move? get() = if (ending is GameEnding.Resignation) Move.Resign else boards.last().lastMove
    val capturedByBlack: Int get() = boards.last().capturedByBlack
    val capturedByWhite: Int get() = boards.last().capturedByWhite
    val moveCount: Int get() = moves.size
    val isOver: Boolean get() = ending != null

    fun copy(): GoGame {
        val clone = GoGame(size, komi, moves.toMutableList(), boards.toMutableList(), positions.toMutableSet())
        clone.toPlay = toPlay
        clone.ending = ending
        clone.score = score
        clone.consecutivePasses = consecutivePasses
        clone.koPoint = koPoint
        return clone
    }

    fun isLegal(point: Point): Boolean = legalError(point) == null

    fun play(point: Point): PlayResult {
        if (isOver) return PlayResult.Failure(PlayError.GAME_OVER)
        legalError(point)?.let { return PlayResult.Failure(it) }

        val player = toPlay
        val (next, captured) = place(point, player)
        val group = next.group(point)
        koPoint = captured.singleOrNull()
            ?.takeIf { group != null && group.stones.size == 1 && group.liberties.size == 1 }
        positions += next
        consecutivePasses = 0
        record(next, player, Move.Play(point), captured.size)
        return PlayResult.Success(captured.size)
    }

    fun pass() {
        if (isOver) return
        consecutivePasses += 1
        koPoint = null
        record(board, toPlay, Move.Pass, captured = 0)
        if (consecutivePasses >= 2) {
            ending = GameEnding.TwoPasses
            score = Scoring.areaScore(board, komi)
        }
    }

    fun resign() {
        if (isOver) return
        ending = GameEnding.Resignation(winner = toPlay.opponent)
    }

    fun resultText(): String = when (val ending = ending) {
        null -> ""
        GameEnding.TwoPasses -> score?.summary ?: "Game over."
        is GameEnding.Resignation ->
            "${toPlay.displayName} resigned. ${ending.winner.displayName} wins."
    }

    private fun record(next: GoBoard, player: Stone, move: Move, captured: Int) {
        moves += MoveRecord(player, move)
        boards += BoardSnapshot(
            board = next,
            lastPoint = (move as? Move.Play)?.point,
            lastMove = move,
            lastMoveColor = player,
            capturedByBlack = capturedByBlack + if (player == Stone.BLACK) captured else 0,
            capturedByWhite = capturedByWhite + if (player == Stone.WHITE) captured else 0,
        )
        toPlay = player.opponent
    }

    private fun legalError(point: Point): PlayError? {
        if (!board.inBounds(point)) return PlayError.OUT_OF_BOUNDS
        if (board[point] != Stone.EMPTY) return PlayError.OCCUPIED
        if (point == koPoint) return PlayError.KO

        val (next, _) = place(point, toPlay)
        if (next.group(point)?.liberties?.isEmpty() == true) return PlayError.SUICIDE
        if (next in positions) return PlayError.SUPERKO
        return null
    }

    /** The position after [color] plays at [point], and the stones that captures. */
    private fun place(point: Point, color: Stone): Pair<GoBoard, Set<Point>> {
        val placed = board.with(color, listOf(point))
        val captured = placed.capturedBy(point, color)
        return placed.with(Stone.EMPTY, captured) to captured
    }
}
