package local.liams.go.beginner.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalViewConfiguration
import androidx.compose.ui.platform.ViewConfiguration
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import local.liams.go.beginner.engine.GoBoard
import local.liams.go.beginner.engine.Point
import local.liams.go.beginner.engine.Stone

private val HistoryBrown = Color(0xFF60423A) // BoardBrown at 45% saturation.
private val LineColor = gray(0.82f)

/** A square board. In history it is tinted, and tapping anywhere returns to the current move. */
@Composable
internal fun BoardView(
    board: GoBoard,
    lastPoint: Point?,
    enabled: Boolean,
    isViewingHistory: Boolean,
    onTap: (Point) -> Unit,
    onReturnToLatest: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val currentOnTap by rememberUpdatedState(onTap)
    Box(
        modifier
            .aspectRatio(1f)
            .clipToBounds()
            .background(if (isViewingHistory) HistoryBrown else BoardBrown),
    ) {
        Canvas(
            Modifier
                .fillMaxSize()
                .pointerInput(board.size, enabled) {
                    if (!enabled) return@pointerInput
                    detectTapGestures { position ->
                        val step = size.width / board.size.toFloat()
                        val point = Point((position.x / step).toInt(), (position.y / step).toInt())
                        currentOnTap(point)
                    }
                },
        ) {
            drawGrid(board.size)
            drawStones(board, lastPoint)
        }

        if (isViewingHistory) {
            Box(
                Modifier
                    .fillMaxSize()
                    .background(gray(0.5f).copy(alpha = 0.18f))
                    .clickable(
                        interactionSource = null,
                        indication = null,
                        role = Role.Button,
                        onClick = onReturnToLatest,
                    )
                    .testTag("history-return-to-latest")
                    .semantics { contentDescription = "Return to current board" },
            )
        } else {
            // Without this, accessibility bounds grow to 48dp each and end up over the wrong points.
            val viewConfiguration = LocalViewConfiguration.current
            val exactBounds = remember(viewConfiguration) {
                object : ViewConfiguration by viewConfiguration {
                    override val minimumTouchTargetSize = DpSize.Zero
                }
            }
            CompositionLocalProvider(LocalViewConfiguration provides exactBounds) {
                PointSemantics(board, enabled) { currentOnTap(it) }
            }
        }
    }
}

/** Invisible per-point nodes so screen readers can read the board and play on it. */
@Composable
private fun PointSemantics(board: GoBoard, enabled: Boolean, onTap: (Point) -> Unit) {
    Column(Modifier.fillMaxSize()) {
        for (y in 0..<board.size) {
            Row(Modifier.weight(1f).fillMaxWidth()) {
                for (x in 0..<board.size) {
                    val point = Point(x, y)
                    val stone = board[point]
                    Box(
                        Modifier
                            .weight(1f)
                            .fillMaxSize()
                            .testTag("point-$x-$y")
                            .semantics {
                                contentDescription = "$x,$y"
                                stateDescription = stone.displayName
                                role = Role.Button
                                if (!enabled) disabled()
                                onClick {
                                    if (enabled) onTap(point)
                                    enabled
                                }
                            },
                    )
                }
            }
        }
    }
}

/** The half-step margin keeps edge stones fully on the board. */
private fun DrawScope.center(point: Point, step: Float) =
    Offset((point.x + 0.5f) * step, (point.y + 0.5f) * step)

private fun DrawScope.drawGrid(boardSize: Int) {
    val step = size.width / boardSize
    val last = boardSize - 1
    for (i in 0..last) {
        drawLine(LineColor, center(Point(0, i), step), center(Point(last, i), step), 1.dp.toPx())
        drawLine(LineColor, center(Point(i, 0), step), center(Point(i, last), step), 1.dp.toPx())
    }

    val stars = if (boardSize == 9) listOf(2, 4, 6) else listOf(3, 9, 15)
    val radius = if (boardSize == 9) 3.5.dp else 3.dp
    for (y in stars) {
        for (x in stars) drawCircle(LineColor, radius.toPx(), center(Point(x, y), step))
    }
}

private fun DrawScope.drawStones(board: GoBoard, lastPoint: Point?) {
    val step = size.width / board.size
    val radius = step * 0.40f
    for (y in 0..<board.size) {
        for (x in 0..<board.size) {
            val point = Point(x, y)
            val stone = board[point]
            if (stone == Stone.EMPTY) continue

            val black = stone == Stone.BLACK
            val center = center(point, step)
            drawCircle(if (black) gray(0.05f) else Color.White, radius, center)
            drawCircle(gray(if (black) 0.75f else 0.15f), radius, center, style = Stroke(1.dp.toPx()))
            if (point == lastPoint) {
                val mark = maxOf(2.dp.toPx(), radius * 0.28f)
                drawCircle(if (black) Color.White else Color.Black, mark, center)
            }
        }
    }
}
