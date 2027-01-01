package local.liams.go.beginner.engine

sealed interface Move {
    data class Play(val point: Point) : Move
    data object Pass : Move
    data object Resign : Move
}
