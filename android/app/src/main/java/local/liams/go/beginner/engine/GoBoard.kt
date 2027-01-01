package local.liams.go.beginner.engine

class Group(val stones: List<Point>, val liberties: Set<Point>)

/** An immutable board position. Equal boards have the same size and stones. */
class GoBoard private constructor(val size: Int, private val cells: List<Stone>) {
    constructor(size: Int) : this(size, List(size * size) { Stone.EMPTY })

    fun inBounds(point: Point): Boolean = point.x in 0..<size && point.y in 0..<size

    operator fun get(point: Point): Stone = cells[index(point)]

    fun count(color: Stone): Int = cells.count { it == color }

    fun with(stone: Stone, at: Collection<Point>): GoBoard {
        val next = cells.toMutableList()
        for (point in at) next[index(point)] = stone
        return GoBoard(size, next)
    }

    fun neighbors(point: Point): List<Point> = listOf(
        Point(point.x - 1, point.y),
        Point(point.x + 1, point.y),
        Point(point.x, point.y - 1),
        Point(point.x, point.y + 1),
    ).filter(::inBounds)

    fun group(at: Point): Group? {
        val color = this[at]
        if (color == Stone.EMPTY) return null

        val seen = linkedSetOf(at)
        val liberties = mutableSetOf<Point>()
        val stack = ArrayDeque(listOf(at))
        while (stack.isNotEmpty()) {
            for (next in neighbors(stack.removeLast())) {
                when (this[next]) {
                    Stone.EMPTY -> liberties += next
                    color -> if (seen.add(next)) stack.addLast(next)
                    else -> Unit
                }
            }
        }
        return Group(seen.toList(), liberties)
    }

    /** Opposing stones left without liberties once [color] has a stone at [point]. */
    fun capturedBy(point: Point, color: Stone): Set<Point> {
        val captured = mutableSetOf<Point>()
        for (neighbor in neighbors(point)) {
            if (this[neighbor] != color.opponent || neighbor in captured) continue
            val group = group(neighbor) ?: continue
            if (group.liberties.isEmpty()) captured += group.stones
        }
        return captured
    }

    private fun index(point: Point): Int = point.y * size + point.x

    override fun equals(other: Any?): Boolean =
        other is GoBoard && size == other.size && cells == other.cells

    override fun hashCode(): Int = 31 * size + cells.hashCode()
}
