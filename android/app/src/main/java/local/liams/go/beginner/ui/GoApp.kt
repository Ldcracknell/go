package local.liams.go.beginner.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import local.liams.go.beginner.GoViewModel

@Composable
fun GoApp(model: GoViewModel) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Color.White,
            onPrimary = Color.Black,
            background = Color.Black,
            surface = gray(0.14f),
            surfaceContainer = gray(0.14f),
            surfaceContainerHigh = gray(0.14f),
            onSurface = Color.White,
            onSurfaceVariant = gray(0.68f),
        ),
    ) {
        CompositionLocalProvider(LocalContentColor provides Color.White) {
            Box(
                Modifier
                    .fillMaxSize()
                    .background(Color.Black)
                    .safeDrawingPadding()
                    .semantics { testTagsAsResourceId = true },
            ) {
                val session = model.session
                if (session == null) {
                    SetupScreen(model.selection, onSelect = model::select, onStart = model::start)
                } else {
                    GameScreen(session, onLeave = model::leave)
                }
            }
        }
    }
}
