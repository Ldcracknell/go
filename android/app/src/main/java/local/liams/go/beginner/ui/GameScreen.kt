package local.liams.go.beginner.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import local.liams.go.beginner.GameSession
import local.liams.go.beginner.engine.Stone

@Composable
internal fun GameScreen(session: GameSession, onLeave: () -> Unit) {
    // The back gesture starts right beside the board, so don't let a stray swipe end a game.
    var confirmLeave by remember { mutableStateOf(false) }
    BackHandler {
        if (session.game.moveCount > 0 && !session.game.isOver) confirmLeave = true else onLeave()
    }
    if (confirmLeave) LeaveDialog(onDismiss = { confirmLeave = false }, onLeave = onLeave)

    if (session.isTwoPlayers) TwoPlayerGame(session, onLeave) else AIGame(session, onLeave)
}

@Composable
private fun LeaveDialog(onDismiss: () -> Unit, onLeave: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Leave this game?") },
        text = { Text("The game in progress will be lost.") },
        confirmButton = { TextButton(onClick = onLeave) { Text("Leave") } },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Keep playing") } },
    )
}

@Composable
private fun AIGame(session: GameSession, onLeave: () -> Unit) {
    Column(Modifier.fillMaxSize()) {
        Row(
            Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 8.dp).heightIn(min = 44.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                session.opponentLabel.orEmpty(),
                Modifier.testTag("opponent-label"),
                color = gray(0.68f),
                style = Type.smallMedium,
            )
            NewGameButton(onLeave)
        }

        CenterArea {
            Row(
                Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    Modifier.weight(1f),
                    horizontalArrangement = Arrangement.spacedBy(7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (!session.isViewingHistory && !session.game.isOver && session.aiFailure == null) {
                        StoneDot(session.game.toPlay)
                    }
                    Text(session.status, Modifier.testTag("status"), style = Type.smallStrong)
                }
                CaptureCounter(Stone.BLACK, session.captures(Stone.BLACK))
                CaptureCounter(Stone.WHITE, session.captures(Stone.WHITE))
            }
            SessionBoard(session)
        }

        Row(
            Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, bottom = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            PassButton(session.canHumanMove, minWidth = 88.dp, height = 44.dp, tag = "pass", onClick = session::pass)
            HistoryArrows(session, size = 44.dp)
        }
    }
}

@Composable
private fun TwoPlayerGame(session: GameSession, onLeave: () -> Unit) {
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        Row(
            Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 8.dp).heightIn(min = 40.dp),
            horizontalArrangement = Arrangement.End,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            NewGameButton(onLeave)
        }

        CenterArea {
            PlayerPanel(
                session,
                Stone.WHITE,
                Modifier.padding(start = 16.dp, end = 16.dp, bottom = 10.dp).rotate(180f),
            )
            SessionBoard(session)
            PlayerPanel(session, Stone.BLACK, Modifier.padding(start = 16.dp, end = 16.dp, top = 10.dp))
        }

        HistoryArrows(session, size = 40.dp, Modifier.padding(bottom = 8.dp))
    }
}

/** Centers the board and its status lines in whatever height the controls leave free. */
@Composable
private fun ColumnScope.CenterArea(content: @Composable ColumnScope.() -> Unit) {
    Column(
        Modifier.weight(1f).fillMaxWidth().padding(vertical = 8.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
        content = content,
    )
}

@Composable
private fun ColumnScope.SessionBoard(session: GameSession) {
    BoardView(
        board = session.board,
        lastPoint = session.displayedLastPoint,
        enabled = session.canHumanMove,
        isViewingHistory = session.isViewingHistory,
        onTap = session::tap,
        onReturnToLatest = session::returnToLatest,
        modifier = Modifier.weight(1f, fill = false).padding(horizontal = 4.dp),
    )
}

@Composable
private fun PlayerPanel(session: GameSession, color: Stone, modifier: Modifier = Modifier) {
    val waiting = !session.isViewingHistory && !session.game.isOver && session.game.toPlay != color
    val suffix = if (color == Stone.WHITE) "-white" else ""
    Row(
        modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                StoneDot(color)
                Text(
                    session.twoPlayerStatus(color),
                    Modifier.testTag("status$suffix"),
                    color = if (waiting) gray(0.48f) else Color.White,
                    style = if (waiting) Type.small else Type.smallStrong,
                )
            }
            Text("Captures ${session.captures(color)}", color = gray(0.62f), style = Type.caption)
        }
        PassButton(session.canPass(color), minWidth = 78.dp, height = 40.dp, tag = "pass$suffix") {
            session.pass(color)
        }
    }
}

@Composable
private fun NewGameButton(onClick: () -> Unit) {
    PanelButton(onClick, Modifier.testTag("new-game")) {
        Text(
            "New game",
            Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
            color = gray(0.78f),
            style = Type.smallMedium,
        )
    }
}

@Composable
private fun PassButton(enabled: Boolean, minWidth: Dp, height: Dp, tag: String, onClick: () -> Unit) {
    PanelButton(onClick, Modifier.testTag(tag).widthIn(min = minWidth).heightIn(min = height), enabled) { color ->
        Text("Pass", Modifier.padding(horizontal = 14.dp), color = color, style = Type.smallMedium)
    }
}

@Composable
private fun HistoryArrows(session: GameSession, size: Dp, modifier: Modifier = Modifier) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        ArrowButton(ChevronLeft, "Previous move", "history-back", session.canStepBack, size, session::stepBack)
        ArrowButton(ChevronRight, "Next move", "history-forward", session.canStepForward, size, session::stepForward)
    }
}

@Composable
private fun ArrowButton(
    icon: List<List<Offset>>,
    label: String,
    tag: String,
    enabled: Boolean,
    size: Dp,
    onClick: () -> Unit,
) {
    PanelButton(
        onClick,
        Modifier.testTag(tag).size(size).semantics { contentDescription = label },
        enabled,
    ) { color ->
        Chevron(icon, color, Modifier.size(16.dp))
    }
}

@Composable
private fun CaptureCounter(color: Stone, count: Int) {
    Row(
        Modifier.clearAndSetSemantics { contentDescription = "${color.displayName} captures $count" },
        horizontalArrangement = Arrangement.spacedBy(5.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        StoneDot(color)
        Text("$count", color = gray(0.72f), style = Type.small)
    }
}
