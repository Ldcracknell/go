import SwiftUI

struct ContentView: View {
    @State private var setup: GameSetup?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let setup {
                GameView(setup: setup) {
                    self.setup = nil
                }
            } else {
                SetupView { chosen in
                    setup = chosen
                }
            }
        }
    }
}

struct SetupView: View {
    let onStart: (GameSetup) -> Void

    @State private var selection: MenuSelection

    init(onStart: @escaping (GameSetup) -> Void) {
        self.onStart = onStart
        _selection = State(initialValue: MenuMemory.load())
    }

    private let boardBrown = Color(.sRGB, red: 125 / 255, green: 59 / 255, blue: 41 / 255, opacity: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Go")
                        .font(.largeTitle.weight(.semibold))

                    menuSection("Mode") {
                        HStack(spacing: 10) {
                            choiceButton("Against AI", selected: !selection.twoPlayers, id: "mode-ai") {
                                selection.twoPlayers = false
                                remember()
                            }
                            choiceButton("Two players", selected: selection.twoPlayers, id: "mode-two") {
                                selection.twoPlayers = true
                                remember()
                            }
                        }
                    }

                    if !selection.twoPlayers {
                        strengthSection
                    }

                    menuSection("Board") {
                        HStack(spacing: 10) {
                            choiceButton("9x9", selected: selection.boardSize == 9, id: "choose-9") {
                                selection.boardSize = 9
                                remember()
                            }
                            choiceButton("19x19", selected: selection.boardSize == 19, id: "choose-19") {
                                selection.boardSize = 19
                                remember()
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button(action: start) {
                Text("Start")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(.black)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("start")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black)
        .foregroundStyle(.white)
    }

    private var strengthSection: some View {
        menuSection("Strength") {
            VStack(spacing: 10) {
                dropdownRow(
                    label: "Style",
                    value: selection.style.displayName,
                    id: "strength-style"
                ) {
                    Picker("Style", selection: styleBinding) {
                        ForEach(StrengthStyle.allCases) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                }

                switch selection.style {
                case .humanRank:
                    dropdownRow(
                        label: "Rank",
                        value: selection.humanRank.displayName,
                        id: "strength-human-rank"
                    ) {
                        Picker("Rank", selection: humanRankBinding) {
                            ForEach(HumanRank.allCases) { rank in
                                Text(rank.displayName).tag(rank)
                            }
                        }
                    }

                case .preAZRank:
                    dropdownRow(
                        label: "Rank",
                        value: selection.preAZRank.displayName,
                        id: "strength-preaz-rank"
                    ) {
                        Picker("Rank", selection: preAZRankBinding) {
                            ForEach(HumanRank.allCases) { rank in
                                Text(rank.displayName).tag(rank)
                            }
                        }
                    }

                case .proYear:
                    dropdownRow(
                        label: "Year",
                        value: String(selection.proYear),
                        id: "strength-pro-year"
                    ) {
                        Picker("Year", selection: proYearBinding) {
                            ForEach(OpponentStrength.allProYears, id: \.self) { year in
                                Text(String(year)).tag(year)
                            }
                        }
                    }

                case .visitsAndRandomness:
                    visitsAndRandomnessControls
                }
            }
        }
    }

    private var visitsAndRandomnessControls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(SearchPreset.allCases) { preset in
                    choiceButton(
                        preset.displayName,
                        selected: selection.search.matchingPreset == preset,
                        id: "preset-\(preset.displayName)"
                    ) {
                        selection.search = preset.settings
                        remember()
                    }
                }
            }

            sliderCard(
                label: "Visits",
                valueText: "\(selection.search.visits)",
                value: visitsBinding,
                range: Double(SearchSettings.minVisits)...Double(SearchSettings.maxVisits),
                step: 1,
                id: "slider-visits"
            )

            sliderCard(
                label: "Move randomness",
                valueText: "\(selection.search.randomnessPercent)%",
                value: randomnessBinding,
                range: SearchSettings.minRandomness...SearchSettings.maxRandomness,
                step: 0.05,
                id: "slider-randomness"
            )

            sliderCard(
                label: "Time limit",
                valueText: String(format: "%.1fs", selection.search.timeLimit),
                value: timeLimitBinding,
                range: SearchSettings.minTimeLimit...SearchSettings.maxTimeLimit,
                step: 0.5,
                id: "slider-time"
            )
        }
    }

    private var styleBinding: Binding<StrengthStyle> {
        Binding(
            get: { selection.style },
            set: { newValue in
                selection.style = newValue
                remember()
            }
        )
    }

    private var humanRankBinding: Binding<HumanRank> {
        Binding(
            get: { selection.humanRank },
            set: { newValue in
                selection.humanRank = newValue
                remember()
            }
        )
    }

    private var preAZRankBinding: Binding<HumanRank> {
        Binding(
            get: { selection.preAZRank },
            set: { newValue in
                selection.preAZRank = newValue
                remember()
            }
        )
    }

    private var proYearBinding: Binding<Int> {
        Binding(
            get: { selection.proYear },
            set: { newValue in
                selection.proYear = newValue
                remember()
            }
        )
    }

    private var visitsBinding: Binding<Double> {
        Binding(
            get: { Double(selection.search.visits) },
            set: { newValue in
                selection.search = SearchSettings(
                    visits: Int(newValue.rounded()),
                    randomness: selection.search.randomness,
                    timeLimit: selection.search.timeLimit
                )
                remember()
            }
        )
    }

    private var randomnessBinding: Binding<Double> {
        Binding(
            get: { selection.search.randomness },
            set: { newValue in
                selection.search = SearchSettings(
                    visits: selection.search.visits,
                    randomness: newValue,
                    timeLimit: selection.search.timeLimit
                )
                remember()
            }
        )
    }

    private var timeLimitBinding: Binding<Double> {
        Binding(
            get: { selection.search.timeLimit },
            set: { newValue in
                selection.search = SearchSettings(
                    visits: selection.search.visits,
                    randomness: selection.search.randomness,
                    timeLimit: newValue
                )
                remember()
            }
        )
    }

    private func menuSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(white: 0.62))
            content()
        }
    }

    private func dropdownRow<MenuContent: View>(
        label: String,
        value: String,
        id: String,
        @ViewBuilder menuContent: () -> MenuContent
    ) -> some View {
        Menu {
            menuContent()
        } label: {
            HStack {
                Text(label)
                    .foregroundStyle(Color(white: 0.68))
                Spacer()
                Text(value)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(white: 0.62))
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Color(white: 0.14))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(white: 0.28), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .accessibilityIdentifier(id)
    }

    private func sliderCard(
        label: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        id: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .foregroundStyle(Color(white: 0.68))
                Spacer()
                Text(valueText)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            Slider(value: value, in: range, step: step)
                .tint(boardBrown)
                .accessibilityIdentifier(id)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(white: 0.14))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color(white: 0.28), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func remember() {
        MenuMemory.save(selection)
    }

    private func choiceButton(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(selected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .foregroundStyle(.white)
                .background(selected ? boardBrown : Color(white: 0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(selected ? boardBrown : Color(white: 0.28), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func start() {
        remember()
        if selection.twoPlayers {
            onStart(GameSetup(size: selection.boardSize, mode: .twoPlayers))
        } else {
            onStart(GameSetup(size: selection.boardSize, mode: .ai(selection.activeStrength)))
        }
    }
}

struct GameView: View {
    @StateObject private var session: GameSession
    let onLeave: () -> Void

    init(setup: GameSetup, onLeave: @escaping () -> Void) {
        _session = StateObject(wrappedValue: GameSession(setup: setup))
        self.onLeave = onLeave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(session.title)
            Text(session.displayStatus)
                .accessibilityIdentifier("status")
                .fixedSize(horizontal: false, vertical: true)
            Text("Captures  Black \(session.displayedCapturedByBlack)  White \(session.displayedCapturedByWhite)")

            BoardView(
                board: session.board,
                lastPoint: session.displayedLastPoint,
                enabled: session.canHumanMove,
                onTap: { session.tap($0) }
            )

            HStack {
                Button("Pass") { session.pass() }
                    .disabled(!session.canHumanMove)
                    .accessibilityIdentifier("pass")
                Spacer()
                HStack(spacing: 8) {
                    Button {
                        session.stepBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(width: 40, height: 36)
                            .contentShape(Rectangle())
                    }
                    .disabled(!session.canStepBack)
                    .accessibilityLabel("Previous move")
                    .accessibilityIdentifier("history-back")

                    Button {
                        session.stepForward()
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .frame(width: 40, height: 36)
                            .contentShape(Rectangle())
                    }
                    .disabled(!session.canStepForward)
                    .accessibilityLabel("Next move")
                    .accessibilityIdentifier("history-forward")
                }
                Spacer()
                Button("New game") {
                    session.cancelAI()
                    onLeave()
                }
                    .accessibilityIdentifier("new-game")
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 8)
        .background(Color.black)
        .foregroundStyle(.white)
        .onDisappear {
            session.cancelAI()
        }
    }
}
