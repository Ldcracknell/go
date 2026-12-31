import SwiftUI

struct ContentView: View {
    @State private var sizeChoice: Int?

    var body: some View {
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

struct SizeChoiceView: View {
    let onChoose: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Go")
                .font(.title)
            Text("Play against amybot-beginner (25k).")
            Text("Choose a board size.")
            Button("9x9") { onChoose(9) }
                .accessibilityIdentifier("choose-9")
            Button("19x19") { onChoose(19) }
                .accessibilityIdentifier("choose-19")
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
            Text("\(session.size)x\(session.size) vs \(session.opponentLevel.displayName) \(session.opponentLevel.rankLabel)")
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
                Button("New game") { onLeave() }
                    .accessibilityIdentifier("new-game")
            }

            Text("You are Black. Suicide is illegal. Simple ko applies. Both pass to end. Capture dead stones before passing. Score is area plus 7.5 komi.")
                .font(.footnote)
            Spacer(minLength: 0)
        }
        .padding()
    }
}
