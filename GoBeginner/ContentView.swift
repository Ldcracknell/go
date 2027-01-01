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

    @State private var twoPlayers: Bool
    @State private var level: OpponentLevel
    @State private var boardSize: Int

    init(onStart: @escaping (GameSetup) -> Void) {
        self.onStart = onStart
        let saved = MenuMemory.load()
        _twoPlayers = State(initialValue: saved.twoPlayers)
        _level = State(initialValue: saved.level)
        _boardSize = State(initialValue: saved.boardSize)
    }

    private let boardBrown = Color(.sRGB, red: 125 / 255, green: 59 / 255, blue: 41 / 255, opacity: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Go")
                .font(.largeTitle.weight(.semibold))

            menuSection("Mode") {
                HStack(spacing: 10) {
                    choiceButton("Against AI", selected: !twoPlayers, id: "mode-ai") {
                        twoPlayers = false
                        remember()
                    }
                    choiceButton("Two players", selected: twoPlayers, id: "mode-two") {
                        twoPlayers = true
                        remember()
                    }
                }
            }

            if !twoPlayers {
                menuSection("Difficulty") {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            levelButton(.kyu12)
                            levelButton(.kyu8)
                        }
                        HStack(spacing: 10) {
                            levelButton(.kyu4)
                            levelButton(.dan1)
                        }
                    }
                }
            }

            menuSection("Board") {
                HStack(spacing: 10) {
                    choiceButton("9x9", selected: boardSize == 9, id: "choose-9") {
                        boardSize = 9
                        remember()
                    }
                    choiceButton("19x19", selected: boardSize == 19, id: "choose-19") {
                        boardSize = 19
                        remember()
                    }
                }
            }

            Spacer(minLength: 12)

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

    private func menuSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(white: 0.62))
            content()
        }
    }

    private func levelButton(_ option: OpponentLevel) -> some View {
        choiceButton(option.displayName, selected: level == option, id: "level-\(option.displayName)") {
            level = option
            remember()
        }
    }

    private func remember() {
        MenuMemory.save(twoPlayers: twoPlayers, level: level, boardSize: boardSize)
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
        if twoPlayers {
            onStart(GameSetup(size: boardSize, mode: .twoPlayers))
        } else {
            onStart(GameSetup(size: boardSize, mode: .ai(level)))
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
            Text(session.status)
                .accessibilityIdentifier("status")
                .fixedSize(horizontal: false, vertical: true)
            Text("Captures  Black \(session.game.capturedByBlack)  White \(session.game.capturedByWhite)")

            BoardView(
                board: session.board,
                lastPoint: session.game.lastPoint,
                enabled: session.canHumanMove,
                onTap: { session.tap($0) }
            )

            HStack {
                Button("Pass") { session.pass() }
                    .disabled(!session.canHumanMove)
                    .accessibilityIdentifier("pass")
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
