import Foundation
import Combine

final class GameSession: ObservableObject {
    @Published private(set) var game: GoGame
    @Published private(set) var status: String
    @Published private(set) var aiThinking = false
    @Published var lastError: String?

    let opponentLevel: OpponentLevel
    private let opponent: GoOpponent
    let humanColor: Stone = .black

    init(size: Int, opponentLevel: OpponentLevel = .amyBotBeginner) {
        self.opponentLevel = opponentLevel
        self.opponent = opponentLevel.makeOpponent()
        self.game = GoGame(size: size)
        self.status = "Black to play"
    }

    var board: GoBoard { game.board }
    var size: Int { game.size }

    func tap(_ point: Point) {
        guard !game.isOver, !aiThinking, game.toPlay == humanColor else { return }
        switch game.play(point) {
        case .success:
            lastError = nil
            publishGame()
            refreshStatus()
            scheduleAIIfNeeded()
        case .failure(let error):
            lastError = error.rawValue
        }
    }

    func pass() {
        guard !game.isOver, !aiThinking, game.toPlay == humanColor else { return }
        game.pass()
        lastError = nil
        publishGame()
        refreshStatus()
        scheduleAIIfNeeded()
    }

    private func scheduleAIIfNeeded() {
        guard !game.isOver, game.toPlay != humanColor else { return }
        aiThinking = true
        status = "\(opponent.displayName) (\(opponent.rankLabel)) to play"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.playAIMove()
        }
    }

    private func playAIMove() {
        defer {
            aiThinking = false
            publishGame()
            refreshStatus()
        }
        guard !game.isOver, game.toPlay != humanColor else { return }

        switch opponent.chooseMove(in: game) {
        case .play(let point):
            if case .failure = game.play(point) {
                game.pass()
            }
        case .pass:
            game.pass()
        case .resign:
            game.resign()
        }
    }

    private func publishGame() {
        // GoGame is a class; reassign so SwiftUI sees the change.
        game = game.copy()
    }

    private func refreshStatus() {
        if game.isOver {
            status = game.resultText()
            return
        }
        if game.toPlay == humanColor {
            var text = "Black to play"
            if game.lastMove == .pass {
                text += "  White passed"
            }
            status = text
        } else {
            status = "\(opponent.displayName) (\(opponent.rankLabel)) to play"
        }
    }
}
