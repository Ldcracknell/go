package local.liams.go.beginner.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.clickable
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import local.liams.go.beginner.engine.Stone

internal fun gray(level: Float) = Color(level, level, level)

internal val BoardBrown = Color(0xFF7D3B29)

internal object Type {
    val title = TextStyle(fontSize = 34.sp, fontWeight = FontWeight.SemiBold)
    val body = TextStyle(fontSize = 17.sp)
    val bodyStrong = TextStyle(fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
    val small = TextStyle(fontSize = 15.sp)
    val smallMedium = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.Medium)
    val smallStrong = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
    val caption = TextStyle(fontSize = 12.sp)
}

internal fun Modifier.panel(
    corner: Dp,
    fill: Color = gray(0.14f),
    outline: Color = gray(0.28f),
): Modifier {
    val shape = RoundedCornerShape(corner)
    return clip(shape).background(fill).border(BorderStroke(1.dp, outline), shape)
}

/** The app's standard small button. [content] gets the color to draw its label in. */
@Composable
internal fun PanelButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    content: @Composable BoxScope.(Color) -> Unit,
) {
    Box(
        modifier = modifier
            .panel(
                corner = 10.dp,
                fill = gray(if (enabled) 0.14f else 0.09f),
                outline = gray(if (enabled) 0.28f else 0.18f),
            )
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        content(if (enabled) Color.White else gray(0.32f))
    }
}

@Composable
internal fun StoneDot(color: Stone) {
    val black = color == Stone.BLACK
    Box(
        Modifier
            .size(10.dp)
            .background(if (black) gray(0.05f) else Color.White, CircleShape)
            .border(1.dp, gray(if (black) 0.75f else 0.25f), CircleShape),
    )
}

/** Strokes each of [lines], given in fractions of the drawing size. */
@Composable
internal fun Chevron(lines: List<List<Offset>>, color: Color, modifier: Modifier = Modifier) {
    Canvas(modifier) {
        for (line in lines) {
            for ((start, end) in line.zipWithNext()) {
                drawLine(
                    color = color,
                    start = Offset(start.x * size.width, start.y * size.height),
                    end = Offset(end.x * size.width, end.y * size.height),
                    strokeWidth = 2.dp.toPx(),
                    cap = StrokeCap.Round,
                )
            }
        }
    }
}

internal val ChevronLeft = listOf(listOf(Offset(0.68f, 0.15f), Offset(0.32f, 0.5f), Offset(0.68f, 0.85f)))
internal val ChevronRight = listOf(listOf(Offset(0.32f, 0.15f), Offset(0.68f, 0.5f), Offset(0.32f, 0.85f)))
internal val ChevronUpDown = listOf(
    listOf(Offset(0.2f, 0.36f), Offset(0.5f, 0.08f), Offset(0.8f, 0.36f)),
    listOf(Offset(0.2f, 0.64f), Offset(0.5f, 0.92f), Offset(0.8f, 0.64f)),
)
