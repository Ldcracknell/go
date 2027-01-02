package local.liams.go.beginner.engine

import java.util.Locale

data class ScoreResult(val blackArea: Int, val whiteArea: Int, val komi: Double) {
    val blackTotal: Double get() = blackArea.toDouble()
    val whiteTotal: Double get() = whiteArea + komi

    val summary: String
        get() {
            val black = format(blackTotal)
            val white = format(whiteTotal)
            return when {
                blackTotal > whiteTotal ->
                    "Black $black, White $white. Black wins by ${format(blackTotal - whiteTotal)}."
                whiteTotal > blackTotal ->
                    "White $white, Black $black. White wins by ${format(whiteTotal - blackTotal)}."
                else -> "Black $black, White $white. Draw."
            }
        }

    private fun format(value: Double): String =
        if (value % 1.0 == 0.0) value.toInt().toString() else String.format(Locale.ROOT, "%.1f", value)
}

object Scoring {
    /**
     * Chinese area scoring: stones on the board plus empty points surrounded by one color.
     * Dead stones still on the board count as alive, so capture them before both players pass.
     */
    fun areaScore(board: GoBoard, komi: Double): ScoreResult {
        var black = board.count(Stone.BLACK)
        var white = board.count(Stone.WHITE)
        val visited = mutableSetOf<Point>()

        for (y in 0..<board.size) {
            for (x in 0..<board.size) {
                val start = Point(x, y)
                if (board[start] != Stone.EMPTY || !visited.add(start)) continue

                var regionSize = 0
                val borders = mutableSetOf<Stone>()
                val stack = ArrayDeque(listOf(start))
                while (stack.isNotEmpty()) {
                    val current = stack.removeLast()
                    regionSize += 1
                    for (next in board.neighbors(current)) {
                        val value = board[next]
                        if (value != Stone.EMPTY) {
                            borders += value
                        } else if (visited.add(next)) {
                            stack.addLast(next)
                        }
                    }
                }

                when (borders.singleOrNull()) {
                    Stone.BLACK -> black += regionSize
                    Stone.WHITE -> white += regionSize
                    else -> Unit
                }
            }
        }

        return ScoreResult(blackArea = black, whiteArea = white, komi = komi)
    }
}
