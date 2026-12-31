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

    @State private var twoPlayers = false
    @State private var level: OpponentLevel = .beginner

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Go")
                .font(.title)

            Text("Mode")
            Button(twoPlayers ? "Against AI" : "Against AI  selected") {
                twoPlayers = false
            }
            .accessibilityIdentifier("mode-ai")
            Button(twoPlayers ? "Two players  selected" : "Two players") {
                twoPlayers = true
            }
            .accessibilityIdentifier("mode-two")

            if !twoPlayers {
                Text("Difficulty")
                ForEach(OpponentLevel.allCases) { option in
                    Button(level == option ? "\(option.displayName)  selected" : option.displayName) {
                        level = option
                    }
                    .accessibilityIdentifier("level-\(option.rawValue)")
                }
            }

            Text("Board")
            Button("9x9") { start(size: 9) }
                .accessibilityIdentifier("choose-9")
            Button("19x19") { start(size: 19) }
                .accessibilityIdentifier("choose-19")
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black)
        .foregroundStyle(.white)
    }

    private func start(size: Int) {
        if twoPlayers {
            onStart(GameSetup(size: size, mode: .twoPlayers))
        } else {
            onStart(GameSetup(size: size, mode: .ai(level)))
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
            if let lastError = session.lastError {
                Text(lastError)
            }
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
                Button("New game") { onLeave() }
                    .accessibilityIdentifier("new-game")
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding()
        .background(Color.black)
        .foregroundStyle(.white)
    }
}
