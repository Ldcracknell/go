import SwiftUI

struct ContentView: View {
    @State private var sizeChoice: Int?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let sizeChoice {
                GameView(size: sizeChoice) {
                    self.sizeChoice = nil
                }
            } else {
                SizeChoiceView { size in
                    sizeChoice = size
                }
            }
        }
    }
}

struct SizeChoiceView: View {
    let onChoose: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Go")
                .font(.title)
            Text("Play against Beginner.")
            Text("Choose a board size.")
            Button("9x9") { onChoose(9) }
                .accessibilityIdentifier("choose-9")
            Button("19x19") { onChoose(19) }
                .accessibilityIdentifier("choose-19")
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black)
        .foregroundStyle(.white)
    }
}

struct GameView: View {
    @StateObject private var session: GameSession
    let onLeave: () -> Void

    init(size: Int, onLeave: @escaping () -> Void) {
        _session = StateObject(wrappedValue: GameSession(size: size))
        self.onLeave = onLeave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(session.size)x\(session.size) vs \(session.opponentLevel.displayName)")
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
                enabled: !session.game.isOver && !session.aiThinking && session.game.toPlay == .black,
                onTap: { session.tap($0) }
            )

            HStack {
                Button("Pass") { session.pass() }
                    .disabled(session.game.isOver || session.aiThinking || session.game.toPlay != .black)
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
