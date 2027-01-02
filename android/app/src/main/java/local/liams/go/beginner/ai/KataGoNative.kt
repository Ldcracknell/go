package local.liams.go.beginner.ai

/** JNI bindings for ThirdParty/katago-bridge. Failures throw [IllegalStateException]. */
internal object KataGoNative {
    const val MOVE_PLAY = 0
    const val MOVE_PASS = 1
    const val MOVE_RESIGN = 2

    init {
        System.loadLibrary("gobeginner")
    }

    external fun create(modelPath: String, humanModelPath: String, threads: Int): Long

    external fun prepare(handle: Long, boardSize: Int, needHumanModel: Boolean)

    external fun resetGame(handle: Long)

    external fun cancel(handle: Long)

    /**
     * [history] holds color, isPass, x and y for each move. A null [humanProfile] selects plain
     * search, which is the only mode that uses the visits, randomness and time arguments.
     * Returns the move kind, x and y.
     */
    external fun chooseMove(
        handle: Long,
        boardSize: Int,
        komi: Double,
        toPlay: Int,
        history: IntArray,
        maxVisits: Int,
        randomness: Double,
        maxTimeSeconds: Double,
        humanProfile: String?,
    ): IntArray
}
