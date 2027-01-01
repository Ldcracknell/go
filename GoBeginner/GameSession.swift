import Foundation
import Combine

final class GameSession: ObservableObject {
    @Published private(set) var game: GoGame
    @Published private(set) var status: String
    @Published private(set) var aiThinking = false

    let setup: GameSetup
    private let opponent: GoOpponent?
    private static let aiQueue = DispatchQueue(label: "local.liams.go.katago", qos: .userInitiated)
    private var isCancelled = false

    init(setup: GameSetup) {
        self.setup = setup
        switch setup.mode {
        case .ai(let strength):
            self.opponent = strength.makeOpponent()
        case .twoPlayers:
            self.opponent = nil
        }
        self.game = GoGame(size: setup.size)
        self.status = "Black to play"

        if let opponent = self.opponent {
            let boardSize = setup.size
            Self.aiQueue.async {
                opponent.prepare(boardSize: boardSize)
                opponent.resetGame()
            }
        }
    }

    deinit {
        cancelAI()
    }

    var board: GoBoard { game.board }
    var size: Int { game.size }

    var title: String {
        switch setup.mode {
        case .ai(let strength):
            return "\(size)x\(size) vs \(strength.displayName)"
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

    func cancelAI() {
        guard !isCancelled else { return }
        isCancelled = true
        opponent?.cancel()
    }

    func tap(_ point: Point) {
        guard canHumanMove else { return }
        switch game.play(point) {
        case .success:
            publishGame()
            refreshStatus()
            scheduleAIIfNeeded()
        case .failure:
            break
        }
    }

    func pass() {
        guard canHumanMove else { return }
        game.pass()
        publishGame()
        refreshStatus()
        scheduleAIIfNeeded()
    }

    private func scheduleAIIfNeeded() {
        guard case .ai = setup.mode, let opponent, !game.isOver, game.toPlay == .white else { return }
        aiThinking = true
        status = "\(opponent.displayName) to play"
        let snapshot = game.copy()

        Self.aiQueue.async { [weak self] in
            let move = opponent.chooseMove(in: snapshot)
            DispatchQueue.main.async {
                guard let self, !self.isCancelled else { return }
                self.applyAIMove(move)
            }
        }
    }

    private func applyAIMove(_ move: Move) {
        defer {
            aiThinking = false
            publishGame()
            refreshStatus()
        }
        guard !game.isOver, game.toPlay == .white else { return }

        switch move {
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
