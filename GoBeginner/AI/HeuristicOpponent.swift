import Foundation

/// Stronger local opponents. They share one evaluator and differ in noise,
/// how reliably they take tactics, and whether they check the reply.
struct HeuristicOpponent: GoOpponent {
    enum Strength {
        case easy
        case medium
        case strong
    }

    let level: Strength

    var id: String {
        switch level {
        case .easy: return "easy"
        case .medium: return "medium"
        case .strong: return "strong"
        }
    }

    var displayName: String {
        switch level {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }

    func chooseMove(in game: GoGame) -> Move {
        if game.isOver { return .pass }
        if shouldResign(game) { return .resign }

        let legal = game.legalPoints()
        if legal.isEmpty { return .pass }

        if let urgent = urgentMove(in: game, legal: legal) {
            return .play(urgent)
        }

        let scored = legal.map { point -> (Point, Double) in
            (point, score(of: point, in: game))
        }
        .sorted { $0.1 > $1.1 }

        let best = scored[0]
        if shouldPass(game: game, bestScore: best.1) {
            return .pass
        }

        if level == .easy, Double.random(in: 0..<1) < 0.06, scored.count > 2 {
            return .play(scored[Int.random(in: 0..<min(3, scored.count))].0)
        }

        if level == .strong {
            let checked = replyCheckedChoice(from: scored, in: game)
            return .play(checked)
        }

        return .play(best.0)
    }

    private func urgentMove(in game: GoGame, legal: [Point]) -> Point? {
        var bestCapture: (Point, Int)?
        var bestSave: (Point, Int)?

        for point in legal {
            let trial = game.copy()
            guard case .success(let captured) = trial.play(point) else { continue }
            if captured > 0 {
                if bestCapture == nil || captured > bestCapture!.1 {
                    bestCapture = (point, captured)
                }
            }
            if let saved = savedGroupSize(playing: point, in: game) {
                if bestSave == nil || saved > bestSave!.1 {
                    bestSave = (point, saved)
                }
            }
        }

        switch level {
        case .easy:
            if let capture = bestCapture, Double.random(in: 0..<1) < 0.85 {
                return capture.0
            }
            if let save = bestSave, Double.random(in: 0..<1) < 0.8 {
                return save.0
            }
        case .medium, .strong:
            if let capture = bestCapture, let save = bestSave {
                return capture.1 >= save.1 ? capture.0 : save.0
            }
            if let capture = bestCapture { return capture.0 }
            if let save = bestSave { return save.0 }
        }
        return nil
    }

    private func savedGroupSize(playing point: Point, in game: GoGame) -> Int? {
        var biggest = 0
        for neighbor in game.board.neighbors(of: point) {
            guard game.board.stone(at: neighbor) == game.toPlay,
                  let group = game.board.group(at: neighbor),
                  group.liberties.count == 1,
                  group.liberties.contains(point) else { continue }
            biggest = max(biggest, group.stones.count)
        }
        return biggest > 0 ? biggest : nil
    }

    private func score(of point: Point, in game: GoGame) -> Double {
        let trial = game.copy()
        guard case .success(let captured) = trial.play(point) else { return -1000 }

        var value = 0.0
        value += Double(captured) * 20

        if let group = trial.board.group(at: point) {
            value += Double(min(group.liberties.count, 5)) * 1.6
            if group.liberties.count == 1 && captured == 0 {
                value -= level == .easy ? 16 : 28
            }
        }

        for neighbor in trial.board.neighbors(of: point) {
            guard trial.board.stone(at: neighbor) == game.toPlay.opponent,
                  let group = trial.board.group(at: neighbor),
                  group.liberties.count == 1 else { continue }
            value += 8 + Double(group.stones.count)
        }

        value += openingAndShape(point: point, game: game)
        value += locality(point: point, game: game)

        if isOwnEye(point, board: game.board, color: game.toPlay) {
            value -= 30
        }

        switch level {
        case .easy:
            value += Double.random(in: -6...6)
        case .medium:
            value += Double.random(in: -2...2)
        case .strong:
            value += Double.random(in: -0.4...0.4)
        }
        return value
    }

    private func replyCheckedChoice(from scored: [(Point, Double)], in game: GoGame) -> Point {
        let candidates = Array(scored.prefix(game.size == 9 ? 10 : 8))
        var bestPoint = candidates[0].0
        var bestValue = -Double.infinity

        for (point, base) in candidates {
            let trial = game.copy()
            guard case .success = trial.play(point) else { continue }
            var value = base

            if let group = trial.board.group(at: point), group.liberties.count == 1 {
                value -= 24
            }

            value -= Double(largestCapturingReply(in: trial)) * 18

            if value > bestValue {
                bestValue = value
                bestPoint = point
            }
        }
        return bestPoint
    }

    /// A capturing reply can only land on the last liberty of a group.
    private func largestCapturingReply(in game: GoGame) -> Int {
        var best = 0
        var checked: Set<Point> = []
        for group in game.board.allGroups() where group.color == game.toPlay.opponent && group.liberties.count == 1 {
            guard let liberty = group.liberties.first, !checked.contains(liberty) else { continue }
            checked.insert(liberty)
            let next = game.copy()
            if case .success(let captured) = next.play(liberty) {
                best = max(best, captured)
            }
        }
        return best
    }

    private func openingAndShape(point: Point, game: GoGame) -> Double {
        let size = game.size
        let edge = min(point.x, point.y, size - 1 - point.x, size - 1 - point.y)
        var value = 0.0
        let opening = game.moveCount < (size == 9 ? 10 : 28)
        if opening {
            if edge == 0 { value -= 12 }
            else if edge == 1 { value -= 4 }
            else if edge == 2 || edge == 3 { value += 5 }
            if isStarPoint(point, size: size) { value += 7 }
        } else if edge == 0 {
            value -= 2
        }
        return value
    }

    private func locality(point: Point, game: GoGame) -> Double {
        guard let last = game.lastPoint else { return 0 }
        let dist = abs(point.x - last.x) + abs(point.y - last.y)
        if dist == 1 { return 4 }
        if dist == 2 { return 2 }
        if dist <= 4 { return 0.4 }
        return level == .easy ? -0.5 : -1.2
    }

    private func isStarPoint(_ point: Point, size: Int) -> Bool {
        let stars = size == 9 ? [2, 4, 6] : [3, 9, 15]
        return stars.contains(point.x) && stars.contains(point.y)
    }

    private func isOwnEye(_ point: Point, board: GoBoard, color: Stone) -> Bool {
        let neighbors = board.neighbors(of: point)
        guard neighbors.count >= 2 else { return false }
        return neighbors.allSatisfy { board.stone(at: $0) == color }
    }

    private func shouldPass(game: GoGame, bestScore: Double) -> Bool {
        let empties = game.board.cells.filter { $0 == .empty }.count
        if game.lastMove == .pass {
            if bestScore < (level == .easy ? 8 : 12) { return true }
            if empties < game.size * 2 { return true }
        }
        if empties < (game.size == 9 ? 8 : 22) && bestScore < 5 {
            return true
        }
        return false
    }

    private func shouldResign(_ game: GoGame) -> Bool {
        let minMoves = game.size == 9 ? 36 : 90
        guard game.moveCount >= minMoves else { return false }
        let estimate = Scoring.areaScore(board: game.board, komi: game.komi)
        let behind = game.toPlay == .white
            ? estimate.blackTotal - estimate.whiteTotal
            : estimate.whiteTotal - estimate.blackTotal
        let threshold = game.size == 9 ? 28.0 : 70.0
        return behind >= threshold
    }
}
