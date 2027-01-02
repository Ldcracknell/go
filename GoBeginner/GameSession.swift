import Foundation
import Combine

final class GameSession: ObservableObject {
    @Published private(set) var game: GoGame
    @Published private(set) var status: String
    @Published private(set) var aiThinking = false
    @Published private(set) var viewedMoveIndex: Int?

    let setup: GameSetup
    private let opponent: GoOpponent?
    private let callbackQueue: DispatchQueue
    private let onGameChange: (GoGame) -> Void
    private static let aiQueue = DispatchQueue(label: "local.liams.go.katago", qos: .userInitiated)
    private var isCancelled = false

    init(
        setup: GameSetup,
        game: GoGame? = nil,
        opponent overrideOpponent: GoOpponent? = nil,
        callbackQueue: DispatchQueue = .main,
        onGameChange: @escaping (GoGame) -> Void = { _ in }
    ) {
        self.setup = setup
        self.callbackQueue = callbackQueue
        self.onGameChange = onGameChange
        if let overrideOpponent {
            self.opponent = overrideOpponent
        } else {
            switch setup.mode {
            case .ai(let strength):
                self.opponent = strength.makeOpponent()
            case .twoPlayers:
                self.opponent = nil
            }
        }
        let initialGame = game ?? GoGame(size: setup.size)
        precondition(initialGame.size == setup.size, "Game size must match setup size.")
        self.game = initialGame
        self.status = ""

        refreshStatus()

        if let opponent = self.opponent {
            let boardSize = setup.size
            Self.aiQueue.async {
                opponent.prepare(boardSize: boardSize)
                opponent.resetGame()
            }
            scheduleAIIfNeeded()
        }
    }

    deinit {
        cancelAI()
    }

    var latestMoveIndex: Int {
        max(0, game.snapshots.count - 1)
    }

    var displayedMoveIndex: Int {
        if let viewedMoveIndex {
            return min(max(0, viewedMoveIndex), latestMoveIndex)
        }
        return latestMoveIndex
    }

    var isViewingHistory: Bool {
        viewedMoveIndex != nil && displayedMoveIndex < latestMoveIndex
    }

    var canStepBack: Bool {
        displayedMoveIndex > 0
    }

    var canStepForward: Bool {
        isViewingHistory
    }

    var displayedSnapshot: BoardSnapshot {
        game.snapshots[displayedMoveIndex]
    }

    var board: GoBoard { displayedSnapshot.board }
    var displayedLastPoint: Point? { displayedSnapshot.lastPoint }
    var displayedCapturedByBlack: Int { displayedSnapshot.capturedByBlack }
    var displayedCapturedByWhite: Int { displayedSnapshot.capturedByWhite }
    var size: Int { game.size }

    var displayStatus: String {
        guard isViewingHistory else { return status }
        let snapshot = displayedSnapshot
        var text = "Move \(displayedMoveIndex) of \(latestMoveIndex)"
        if snapshot.lastMove == .pass, let color = snapshot.lastMoveColor {
            text += "  \(color.name) passed"
        }
        return text
    }

    var isTwoPlayers: Bool {
        if case .twoPlayers = setup.mode {
            return true
        }
        return false
    }

    var opponentLabel: String? {
        switch setup.mode {
        case .ai(let strength):
            return strength.displayName
        case .twoPlayers:
            return nil
        }
    }

    var title: String {
        opponentLabel ?? ""
    }

    var canHumanMove: Bool {
        guard !isViewingHistory, !game.isOver, !aiThinking else { return false }
        switch setup.mode {
        case .twoPlayers:
            return true
        case .ai:
            return game.toPlay == .black
        }
    }

    func canPass(for color: Stone) -> Bool {
        canHumanMove && game.toPlay == color
    }

    func captures(for color: Stone) -> Int {
        switch color {
        case .black: return displayedCapturedByBlack
        case .white: return displayedCapturedByWhite
        case .empty: return 0
        }
    }

    func twoPlayerStatus(for color: Stone) -> String {
        if isViewingHistory {
            return displayStatus
        }
        if game.isOver {
            return game.resultText()
        }
        if game.toPlay == color {
            var text = "\(color.name) to play"
            if game.lastMove == .pass {
                text += " · \(color.opponent.name) passed"
            }
            return text
        }
        return "\(game.toPlay.name) to play"
    }

    func stepBack() {
        let current = displayedMoveIndex
        guard current > 0 else { return }
        viewedMoveIndex = current - 1
    }

    func stepForward() {
        guard let current = viewedMoveIndex else { return }
        let next = current + 1
        if next >= latestMoveIndex {
            viewedMoveIndex = nil
        } else {
            viewedMoveIndex = next
        }
    }

    func returnToLatest() {
        guard isViewingHistory else { return }
        viewedMoveIndex = nil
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
            viewedMoveIndex = nil
            publishGame()
            refreshStatus()
            onGameChange(game)
            scheduleAIIfNeeded()
        case .failure:
            break
        }
    }

    func pass() {
        guard canHumanMove else { return }
        game.pass()
        viewedMoveIndex = nil
        publishGame()
        refreshStatus()
        onGameChange(game)
        scheduleAIIfNeeded()
    }

    func pass(for color: Stone) {
        guard canPass(for: color) else { return }
        pass()
    }

    private func scheduleAIIfNeeded() {
        guard case .ai = setup.mode, let opponent, !game.isOver, game.toPlay == .white else { return }
        aiThinking = true
        status = "\(opponent.displayName) to play"
        let snapshot = game.copy()
        let callbackQueue = self.callbackQueue

        Self.aiQueue.async { [weak self] in
            let move = opponent.chooseMove(in: snapshot)
            callbackQueue.async {
                guard let self, !self.isCancelled else { return }
                self.applyAIMove(move)
            }
        }
    }

    private func applyAIMove(_ move: Move) {
        guard !game.isOver, game.toPlay == .white else {
            aiThinking = false
            return
        }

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
        viewedMoveIndex = nil
        aiThinking = false
        publishGame()
        refreshStatus()
        onGameChange(game)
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
