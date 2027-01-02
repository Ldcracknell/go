import SwiftUI

private struct ActiveGame {
    let setup: GameSetup
    let initialGame: GoGame
}

struct ContentView: View {
    @State private var activeGame: ActiveGame?

    init() {
        let selection = MenuMemory.load()
        if let saved = GameMemory.load(size: selection.boardSize) {
            _activeGame = State(initialValue: ActiveGame(setup: selection.gameSetup, initialGame: saved))
        } else {
            _activeGame = State(initialValue: nil)
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let activeGame {
                GameView(setup: activeGame.setup, initialGame: activeGame.initialGame) {
                    GameMemory.clear()
                    self.activeGame = nil
                }
            } else {
                SetupView { chosen in
                    let fresh = GoGame(size: chosen.size)
                    GameMemory.save(fresh)
                    activeGame = ActiveGame(setup: chosen, initialGame: fresh)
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
        onStart(selection.gameSetup)
    }
}

struct GameView: View {
    @StateObject private var session: GameSession
    let onLeave: () -> Void

    init(setup: GameSetup, initialGame: GoGame? = nil, onLeave: @escaping () -> Void) {
        _session = StateObject(
            wrappedValue: GameSession(
                setup: setup,
                game: initialGame,
                onGameChange: { GameMemory.save($0) }
            )
        )
        self.onLeave = onLeave
    }

    var body: some View {
        SwiftUI.Group {
            if session.isTwoPlayers {
                twoPlayerBody
            } else {
                aiBody
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .foregroundStyle(.white)
        .onDisappear {
            session.cancelAI()
        }
    }

    private var aiBody: some View {
        VStack(spacing: 0) {
            HStack {
                if let rating = session.opponentLabel {
                    Text(rating)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(white: 0.68))
                        .accessibilityIdentifier("opponent-label")
                }
                Spacer()
                newGameButton
            }
            .frame(height: 44)
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Spacer(minLength: 8)

            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 7) {
                    if !session.isViewingHistory && !session.game.isOver {
                        stoneDot(session.game.toPlay, size: 10)
                    }
                    Text(session.displayStatus)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.white)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("status")
                }
                Spacer(minLength: 8)
                HStack(spacing: 12) {
                    captureCounter(color: .black, count: session.displayedCapturedByBlack)
                    captureCounter(color: .white, count: session.displayedCapturedByWhite)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            boardSection

            Spacer(minLength: 8)

            HStack {
                pillButton(
                    title: "Pass",
                    disabled: !session.canHumanMove,
                    minWidth: 88,
                    height: 44,
                    id: "pass"
                ) {
                    session.pass()
                }
                Spacer()
                historyArrows(buttonSize: 44)
            }
            .frame(height: 44)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private var twoPlayerBody: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                newGameButton
            }
            .frame(height: 40)
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Spacer(minLength: 8)

            twoPlayerPanel(for: .white)
                .rotationEffect(.degrees(180))
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

            boardSection

            twoPlayerPanel(for: .black)
                .padding(.horizontal, 16)
                .padding(.top, 10)

            Spacer(minLength: 8)

            HStack {
                Spacer()
                historyArrows(buttonSize: 40)
                Spacer()
            }
            .frame(height: 40)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private func twoPlayerPanel(for color: Stone) -> some View {
        let isActiveTurn = !session.isViewingHistory && !session.game.isOver && session.game.toPlay == color
        let isHighlighted = isActiveTurn || session.isViewingHistory || session.game.isOver
        let canPass = session.canPass(for: color)

        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    stoneDot(color, size: 10)
                    Text(session.twoPlayerStatus(for: color))
                        .font(.subheadline.weight(isHighlighted ? .semibold : .regular))
                        .foregroundStyle(isHighlighted ? Color.white : Color(white: 0.48))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(color == .black ? "status" : "status-white")
                }
                Text("Captures \(session.captures(for: color))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color(white: 0.62))
            }

            Spacer(minLength: 8)

            pillButton(
                title: "Pass",
                disabled: !canPass,
                minWidth: 78,
                height: 40,
                id: color == .black ? "pass" : "pass-white"
            ) {
                session.pass(for: color)
            }
        }
    }

    private var boardSection: some View {
        BoardView(
            board: session.board,
            lastPoint: session.displayedLastPoint,
            enabled: session.canHumanMove,
            isViewingHistory: session.isViewingHistory,
            onTap: { session.tap($0) },
            onReturnToLatest: { session.returnToLatest() }
        )
        .padding(.horizontal, 4)
    }

    private var newGameButton: some View {
        Button {
            session.cancelAI()
            onLeave()
        } label: {
            Text("New game")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(white: 0.78))
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(Color(white: 0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color(white: 0.28), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("new-game")
    }

    private func historyArrows(buttonSize: CGFloat) -> some View {
        HStack(spacing: 8) {
            arrowButton(
                systemName: "chevron.left",
                label: "Previous move",
                id: "history-back",
                disabled: !session.canStepBack,
                size: buttonSize
            ) {
                session.stepBack()
            }
            arrowButton(
                systemName: "chevron.right",
                label: "Next move",
                id: "history-forward",
                disabled: !session.canStepForward,
                size: buttonSize
            ) {
                session.stepForward()
            }
        }
    }

    private func arrowButton(
        systemName: String,
        label: String,
        id: String,
        disabled: Bool,
        size: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(disabled ? Color(white: 0.30) : Color.white)
                .frame(width: size, height: size)
                .background(disabled ? Color(white: 0.09) : Color(white: 0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(disabled ? Color(white: 0.18) : Color(white: 0.28), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func pillButton(
        title: String,
        disabled: Bool,
        minWidth: CGFloat,
        height: CGFloat,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(disabled ? Color(white: 0.32) : Color.white)
                .padding(.horizontal, 14)
                .frame(minWidth: minWidth)
                .frame(height: height)
                .background(disabled ? Color(white: 0.09) : Color(white: 0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(disabled ? Color(white: 0.18) : Color(white: 0.28), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .accessibilityIdentifier(id)
    }

    private func captureCounter(color: Stone, count: Int) -> some View {
        HStack(spacing: 5) {
            stoneDot(color, size: 10)
            Text("\(count)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(Color(white: 0.72))
        }
    }

    private func stoneDot(_ color: Stone, size: CGFloat) -> some View {
        Circle()
            .fill(color == .black ? Color(white: 0.05) : Color.white)
            .overlay(
                Circle()
                    .stroke(color == .black ? Color(white: 0.75) : Color(white: 0.25), lineWidth: 1)
            )
            .frame(width: size, height: size)
    }
}
