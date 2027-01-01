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

/** Process-wide, so the loaded networks outlive any one activity. */
private object KataGo {
    val executor = Executors.newSingleThreadExecutor { Thread(it, "katago") }
    private var runtime: KataGoRuntime? = null

    fun runtime(context: Context): KataGoRuntime =
        runtime ?: KataGoRuntime(context).also { runtime = it }
}

/** Keeps the menu and the game in progress across activity recreation. */
class GoViewModel(application: Application) : AndroidViewModel(application) {
    private val memory = MenuMemory(application.getSharedPreferences("menu", Context.MODE_PRIVATE))

    var selection by mutableStateOf(memory.load())
        private set
    var session by mutableStateOf<GameSession?>(null)
        private set

    fun select(next: MenuSelection) {
        if (next == selection) return
        selection = next
        memory.save(next)
    }

    fun start() {
        val app = getApplication<Application>()
        session = GameSession(
            size = selection.boardSize,
            opponent = if (selection.twoPlayers) null else KataGoOpponent(KataGo.runtime(app), selection.strength),
            aiExecutor = KataGo.executor,
            mainExecutor = ContextCompat.getMainExecutor(app),
        )
    }

    fun leave() {
        session?.cancel()
        session = null
    }

    override fun onCleared() = leave()
}
