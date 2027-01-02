package local.liams.go.beginner.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.SliderState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import java.util.Locale
import kotlin.math.roundToInt
import local.liams.go.beginner.MenuSelection
import local.liams.go.beginner.ai.HumanRank
import local.liams.go.beginner.ai.OpponentStrength
import local.liams.go.beginner.ai.SearchPreset
import local.liams.go.beginner.ai.SearchSettings
import local.liams.go.beginner.ai.StrengthStyle

@Composable
internal fun SetupScreen(
    selection: MenuSelection,
    onSelect: (MenuSelection) -> Unit,
    onStart: () -> Unit,
) {
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        Column(
            Modifier
                .widthIn(max = 600.dp)
                .padding(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Column(
                Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(22.dp),
            ) {
                Text("Go", style = Type.title)

                Section("Mode") {
                    Choices {
                        Choice("Against AI", !selection.twoPlayers, "mode-ai") {
                            onSelect(selection.copy(twoPlayers = false))
                        }
                        Choice("Two players", selection.twoPlayers, "mode-two") {
                            onSelect(selection.copy(twoPlayers = true))
                        }
                    }
                }

                if (!selection.twoPlayers) {
                    Section("Strength") { StrengthControls(selection, onSelect) }
                }

                Section("Board") {
                    Choices {
                        for (size in listOf(9, 19)) {
                            Choice("${size}x$size", selection.boardSize == size, "choose-$size") {
                                onSelect(selection.copy(boardSize = size))
                            }
                        }
                    }
                }
            }

            Box(
                Modifier
                    .fillMaxWidth()
                    .heightIn(min = 52.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(Color.White)
                    .clickable(role = Role.Button, onClick = onStart)
                    .testTag("start"),
                contentAlignment = Alignment.Center,
            ) {
                Text("Start", color = Color.Black, style = Type.bodyStrong)
            }
        }
    }
}

@Composable
private fun StrengthControls(selection: MenuSelection, onSelect: (MenuSelection) -> Unit) {
    Dropdown("Style", selection.style, StrengthStyle.entries, StrengthStyle::displayName, "strength-style") {
        onSelect(selection.copy(style = it))
    }
    when (selection.style) {
        StrengthStyle.HUMAN_RANK ->
            Dropdown("Rank", selection.humanRank, HumanRank.all, HumanRank::label, "strength-human-rank") {
                onSelect(selection.copy(humanRank = it))
            }
        StrengthStyle.PRE_AZ_RANK ->
            Dropdown("Rank", selection.preAZRank, HumanRank.all, HumanRank::label, "strength-preaz-rank") {
                onSelect(selection.copy(preAZRank = it))
            }
        StrengthStyle.PRO_YEAR ->
            Dropdown("Year", selection.proYear, ProYears, Int::toString, "strength-pro-year") {
                onSelect(selection.copy(proYear = it))
            }
        StrengthStyle.VISITS_AND_RANDOMNESS ->
            SearchControls(selection.search) { onSelect(selection.copy(search = it)) }
    }
}

private val ProYears = OpponentStrength.PRO_YEARS.toList()

@Composable
private fun SearchControls(search: SearchSettings, onChange: (SearchSettings) -> Unit) {
    Choices(spacing = 8) {
        for (preset in SearchPreset.entries) {
            Choice(preset.displayName, search.matchingPreset == preset, "preset-${preset.displayName}") {
                onChange(preset.settings)
            }
        }
    }
    SliderCard(
        label = "Visits",
        valueText = "${search.visits}",
        value = search.visits.toFloat(),
        range = SearchSettings.VISITS.first.toFloat()..SearchSettings.VISITS.last.toFloat(),
        tag = "slider-visits",
    ) { onChange(search.with(visits = it.roundToInt())) }
    SliderCard(
        label = "Move randomness",
        valueText = "${search.randomnessPercent}%",
        value = search.randomness.toFloat(),
        range = SearchSettings.RANDOMNESS.toFloatRange(),
        steps = 19,
        tag = "slider-randomness",
    ) { onChange(search.with(randomness = it.toDouble())) }
    SliderCard(
        label = "Time limit",
        valueText = String.format(Locale.ROOT, "%.1fs", search.timeLimit),
        value = search.timeLimit.toFloat(),
        range = SearchSettings.TIME_LIMIT.toFloatRange(),
        steps = 18,
        tag = "slider-time",
    ) { onChange(search.with(timeLimit = it.toDouble())) }
}

private fun ClosedFloatingPointRange<Double>.toFloatRange() = start.toFloat()..endInclusive.toFloat()

@Composable
private fun Section(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(title, color = gray(0.62f), style = Type.smallStrong)
        content()
    }
}

@Composable
private fun Choices(spacing: Int = 10, content: @Composable RowScope.() -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(spacing.dp), content = content)
}

@Composable
private fun RowScope.Choice(title: String, selected: Boolean, tag: String, onClick: () -> Unit) {
    Box(
        Modifier
            .weight(1f)
            .heightIn(min = 48.dp)
            .panel(
                corner = 12.dp,
                fill = if (selected) BoardBrown else gray(0.14f),
                outline = if (selected) BoardBrown else gray(0.28f),
            )
            .selectable(selected, role = Role.RadioButton, onClick = onClick)
            .testTag(tag),
        contentAlignment = Alignment.Center,
    ) {
        Text(title, textAlign = TextAlign.Center, style = if (selected) Type.bodyStrong else Type.body)
    }
}

@Composable
private fun <T> Dropdown(
    label: String,
    value: T,
    options: List<T>,
    text: (T) -> String,
    tag: String,
    onSelect: (T) -> Unit,
) {
    var expanded by remember { mutableStateOf(false) }
    Box {
        Row(
            Modifier
                .fillMaxWidth()
                .heightIn(min = 48.dp)
                .panel(12.dp)
                .clickable(role = Role.DropdownList) { expanded = true }
                .testTag(tag)
                .padding(horizontal = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(label, Modifier.weight(1f), color = gray(0.68f), style = Type.body)
            Text(text(value), style = Type.bodyStrong)
            Chevron(ChevronUpDown, gray(0.62f), Modifier.size(10.dp, 16.dp))
        }

        DropdownMenu(expanded, onDismissRequest = { expanded = false }) {
            // A lazy list, since there are over two hundred pro years. It needs a fixed size here.
            val visibleRows = minOf(options.size, 7)
            val listState = rememberLazyListState(
                initialFirstVisibleItemIndex = (options.indexOf(value) - visibleRows / 2).coerceAtLeast(0),
            )
            LazyColumn(Modifier.size(260.dp, (48 * visibleRows).dp), listState) {
                items(options) { option ->
                    val selected = option == value
                    Row(
                        Modifier
                            .fillMaxWidth()
                            .heightIn(min = 48.dp)
                            .selectable(selected, role = Role.RadioButton) {
                                expanded = false
                                onSelect(option)
                            }
                            .background(if (selected) BoardBrown else Color.Transparent)
                            .padding(horizontal = 16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(text(option), style = if (selected) Type.bodyStrong else Type.body)
                    }
                }
            }
        }
    }
}

@Composable
private fun SliderCard(
    label: String,
    valueText: String,
    value: Float,
    range: ClosedFloatingPointRange<Float>,
    tag: String,
    steps: Int = 0,
    onChange: (Float) -> Unit,
) {
    val currentValue by rememberUpdatedState(value)
    Column(Modifier.fillMaxWidth().panel(12.dp).padding(horizontal = 14.dp, vertical = 10.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(label, color = gray(0.68f), style = Type.body)
            Text(valueText, style = Type.bodyStrong)
        }
        val state = remember(range, steps) { SliderState(value, steps = steps, trackRange = range) }
        SideEffect {
            if (state.value != value) state.value = value
        }
        Slider(
            state = state,
            onValueChange = onChange,
            onValueChangeFinished = { state.value = currentValue },
            modifier = Modifier.testTag(tag).semantics {
                contentDescription = label
                stateDescription = valueText
            },
            colors = SliderDefaults.colors(
                thumbColor = Color.White,
                activeTrackColor = BoardBrown,
                inactiveTrackColor = gray(0.28f),
                activeTickColor = Color.Transparent,
                inactiveTickColor = Color.Transparent,
            ),
        )
    }
}
