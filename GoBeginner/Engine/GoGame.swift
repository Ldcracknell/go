import Foundation

enum PlayError: String, Error {
    case gameOver = "The game is already over."
    case occupied = "That point is occupied."
    case suicide = "Suicide is illegal."
    case ko = "Ko: that recapture is illegal."
    case superko = "That move repeats an earlier board position."
    case outOfBounds = "That point is off the board."
}

enum GameEnding: Equatable {
    case twoPasses
    case resignation(winner: Stone)
}

struct MoveRecord: Equatable {
    let color: Stone
    let move: Move
}

struct BoardSnapshot: Equatable {
    let board: GoBoard
    let lastPoint: Point?
    let lastMove: Move?
    let lastMoveColor: Stone?
    let capturedByBlack: Int
    let capturedByWhite: Int
}

final class GoGame {
    let size: Int
    let komi: Double
    private(set) var board: GoBoard
    private(set) var toPlay: Stone
    private(set) var consecutivePasses: Int
    private(set) var lastMove: Move?
    private(set) var lastPoint: Point?
    private(set) var capturedByBlack: Int
    private(set) var capturedByWhite: Int
    private(set) var moveCount: Int
    private(set) var moveHistory: [MoveRecord]
    private(set) var snapshots: [BoardSnapshot]
    private(set) var ending: GameEnding?
    private(set) var score: ScoreResult?
    private var positionHistory: Set<Int>
    private var koPoint: Point?

    var isOver: Bool { ending != nil }

    init(size: Int, komi: Double = 7.5) {
        precondition(size == 9 || size == 19, "Only 9x9 and 19x19 are supported.")
        let initialBoard = GoBoard(size: size)
        self.size = size
        self.komi = komi
        self.board = initialBoard
        self.toPlay = .black
        self.consecutivePasses = 0
        self.capturedByBlack = 0
        self.capturedByWhite = 0
        self.moveCount = 0
        self.moveHistory = []
        self.snapshots = [
            BoardSnapshot(
                board: initialBoard,
                lastPoint: nil,
                lastMove: nil,
                lastMoveColor: nil,
                capturedByBlack: 0,
                capturedByWhite: 0
            )
        ]
        self.positionHistory = [initialBoard.hashValueForSuperko()]
    }

    func copy() -> GoGame {
        let clone = GoGame(size: size, komi: komi)
        clone.board = board
        clone.toPlay = toPlay
        clone.consecutivePasses = consecutivePasses
        clone.lastMove = lastMove
        clone.lastPoint = lastPoint
        clone.capturedByBlack = capturedByBlack
        clone.capturedByWhite = capturedByWhite
        clone.moveCount = moveCount
        clone.moveHistory = moveHistory
        clone.snapshots = snapshots
        clone.ending = ending
        clone.score = score
        clone.positionHistory = positionHistory
        clone.koPoint = koPoint
        return clone
    }

    func isLegal(_ point: Point, for color: Stone? = nil) -> Bool {
        legalError(for: point, color: color ?? toPlay) == nil
    }

    func legalPoints(for color: Stone? = nil) -> [Point] {
        let player = color ?? toPlay
        var points: [Point] = []
        for y in 0..<size {
            for x in 0..<size {
                let point = Point(x: x, y: y)
                if isLegal(point, for: player) {
                    points.append(point)
                }
            }
        }
        return points
    }

    @discardableResult
    func play(_ point: Point) -> Result<Int, PlayError> {
        if isOver { return .failure(.gameOver) }
        if let error = legalError(for: point, color: toPlay) {
            return .failure(error)
        }

        let player = toPlay
        let captured = applyPlay(point, color: player)
        consecutivePasses = 0
        lastMove = .play(point)
        lastPoint = point
        moveCount += 1
        moveHistory.append(MoveRecord(color: player, move: .play(point)))
        if player == .black {
            capturedByBlack += captured
        } else {
            capturedByWhite += captured
        }
        snapshots.append(
            BoardSnapshot(
                board: board,
                lastPoint: lastPoint,
                lastMove: lastMove,
                lastMoveColor: player,
                capturedByBlack: capturedByBlack,
                capturedByWhite: capturedByWhite
            )
        )
        toPlay = player.opponent
        return .success(captured)
    }

    func pass() {
        guard !isOver else { return }
        let player = toPlay
        consecutivePasses += 1
        lastMove = .pass
        lastPoint = nil
        koPoint = nil
        moveCount += 1
        moveHistory.append(MoveRecord(color: player, move: .pass))
        snapshots.append(
            BoardSnapshot(
                board: board,
                lastPoint: nil,
                lastMove: .pass,
                lastMoveColor: player,
                capturedByBlack: capturedByBlack,
                capturedByWhite: capturedByWhite
            )
        )
        toPlay = player.opponent
        if consecutivePasses >= 2 {
            finishByScoring()
        }
    }

    func resign() {
        guard !isOver else { return }
        let winner = toPlay.opponent
        ending = .resignation(winner: winner)
        lastMove = .resign
        score = nil
    }

    func resultText() -> String {
        switch ending {
        case .none:
            return ""
        case .twoPasses:
            return score?.summary ?? "Game over."
        case .resignation(let winner):
            return "\(toPlay.name) resigned. \(winner.name) wins."
        }
    }

    private func finishByScoring() {
        ending = .twoPasses
        score = Scoring.areaScore(board: board, komi: komi)
    }

    private func legalError(for point: Point, color: Stone) -> PlayError? {
        if !board.inBounds(point) { return .outOfBounds }
        if board.stone(at: point) != .empty { return .occupied }
        if let koPoint, koPoint == point { return .ko }

        var trial = board
        trial.setStone(color, at: point)
        let captured = capturedPoints(on: trial, afterPlaying: point, color: color)
        for capturedPoint in captured {
            trial.setStone(.empty, at: capturedPoint)
        }
        if let group = trial.group(at: point), group.liberties.isEmpty {
            return .suicide
        }
        if positionHistory.contains(trial.hashValueForSuperko()) {
            return .superko
        }
        return nil
    }

    @discardableResult
    private func applyPlay(_ point: Point, color: Stone) -> Int {
        board.setStone(color, at: point)
        let captured = capturedPoints(on: board, afterPlaying: point, color: color)
        for capturedPoint in captured {
            board.setStone(.empty, at: capturedPoint)
        }

        if captured.count == 1, let group = board.group(at: point), group.stones.count == 1, group.liberties.count == 1 {
            koPoint = captured[0]
        } else {
            koPoint = nil
        }

        positionHistory.insert(board.hashValueForSuperko())
        return captured.count
    }

    private func capturedPoints(on board: GoBoard, afterPlaying point: Point, color: Stone) -> [Point] {
        var captured: [Point] = []
        var seenGroups: Set<Point> = []
        for neighbor in board.neighbors(of: point) {
            if board.stone(at: neighbor) != color.opponent { continue }
            if seenGroups.contains(neighbor) { continue }
            guard let group = board.group(at: neighbor) else { continue }
            seenGroups.formUnion(group.stones)
            if group.liberties.isEmpty {
                captured.append(contentsOf: group.stones)
            }
        }
        return captured
    }
}
