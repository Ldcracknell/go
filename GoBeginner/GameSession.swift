import Foundation
import Combine

final class GameSession: ObservableObject {
    @Published private(set) var game: GoGame
    @Published private(set) var status: String
    @Published private(set) var aiThinking = false
    @Published var lastError: String?

    let setup: GameSetup
    private let opponent: GoOpponent?

    init(setup: GameSetup) {
        self.setup = setup
        switch setup.mode {
        case .ai(let level):
            self.opponent = level.makeOpponent()
        case .twoPlayers:
            self.opponent = nil
        }
        self.game = GoGame(size: setup.size)
        self.status = "Black to play"
    }

    var board: GoBoard { game.board }
    var size: Int { game.size }

    var title: String {
        switch setup.mode {
        case .ai(let level):
            return "\(size)x\(size) vs \(level.displayName)"
        case .twoPlayers:
            return "\(size)x\(size) two players"
        }
    }

    var canHumanMove: Bool {
        guard !game.isOver, !aiThinking else { return false }
        switch setup.mode {
        case .twoPlayers:
            return true
        case .ai:
            return game.toPlay == .black
        }
    }

    func tap(_ point: Point) {
        guard canHumanMove else { return }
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
        guard canHumanMove else { return }
        game.pass()
        lastError = nil
        publishGame()
        refreshStatus()
        scheduleAIIfNeeded()
    }

    private func scheduleAIIfNeeded() {
        guard case .ai = setup.mode, let opponent, !game.isOver, game.toPlay == .white else { return }
        aiThinking = true
        status = "\(opponent.displayName) to play"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.playAIMove()
        }
    }

    private func playAIMove() {
        defer {
            aiThinking = false
            publishGame()
            refreshStatus()
        }
        guard let opponent, !game.isOver, game.toPlay == .white else { return }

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
        game = game.copy()
    }

    private func refreshStatus() {
        if game.isOver {
            status = game.resultText()
            return
        }
        let side = game.toPlay.name
        if case .ai = setup.mode, game.toPlay == .white, let opponent {
            status = "\(opponent.displayName) to play"
            return
        }
        var text = "\(side) to play"
        if game.lastMove == .pass {
            text += "  \(game.toPlay.opponent.name) passed"
        }
        status = text
    }
}
