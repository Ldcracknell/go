package local.liams.go.beginner.engine

/** [code] matches the color values used by the KataGo bridge. */
enum class Stone(val code: Int, val displayName: String) {
    EMPTY(0, "Empty"),
    BLACK(1, "Black"),
    WHITE(2, "White");

    val opponent: Stone
        get() = when (this) {
            BLACK -> WHITE
            WHITE -> BLACK
            EMPTY -> EMPTY
        }
}
