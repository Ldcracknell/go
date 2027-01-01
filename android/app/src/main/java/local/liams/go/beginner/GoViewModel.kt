package local.liams.go.beginner

import android.app.Application
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.lifecycle.AndroidViewModel
import java.util.concurrent.Executors
import local.liams.go.beginner.ai.KataGoOpponent
import local.liams.go.beginner.ai.KataGoRuntime
import local.liams.go.beginner.engine.GoGame

/** Process-wide, so the loaded networks outlive any one activity. */
private object KataGo {
    val executor = Executors.newSingleThreadExecutor { Thread(it, "katago") }
    private var runtime: KataGoRuntime? = null

    fun runtime(context: Context): KataGoRuntime =
        runtime ?: KataGoRuntime(context).also { runtime = it }
}

/** Keeps the menu and the current game, which comes back even after the app has been closed. */
class GoViewModel(application: Application) : AndroidViewModel(application) {
    private val preferences = application.getSharedPreferences("menu", Context.MODE_PRIVATE)
    private val memory = MenuMemory(preferences)
    private val gameMemory = GameMemory(preferences)

    var selection by mutableStateOf(memory.load())
        private set
    var session by mutableStateOf(gameMemory.load(selection.boardSize)?.let(::openSession))
        private set

    fun select(next: MenuSelection) {
        if (next == selection) return
        selection = next
        memory.save(next)
    }

    fun start() {
        // The menu is out of reach during a game, so its saved state is also the game's setup.
        memory.save(selection)
        val game = GoGame(selection.boardSize)
        gameMemory.save(game)
        session = openSession(game)
    }

    fun leave() {
        session?.cancel()
        session = null
        gameMemory.clear()
    }

    private fun openSession(game: GoGame): GameSession {
        val app = getApplication<Application>()
        return GameSession(
            game = game,
            opponent = if (selection.twoPlayers) null else KataGoOpponent(KataGo.runtime(app), selection.strength),
            aiExecutor = KataGo.executor,
            mainExecutor = ContextCompat.getMainExecutor(app),
            onGameChange = gameMemory::save,
        )
    }

    /** Stops the AI but leaves the game saved. */
    override fun onCleared() {
        session?.cancel()
    }
}
