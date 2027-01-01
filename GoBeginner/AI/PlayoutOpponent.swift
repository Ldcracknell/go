import Foundation

/// Stronger than 12k. It tries candidate moves, finishes short games with the 12k player,
/// and keeps the candidate with the best average result.
struct PlayoutOpponent: GoOpponent {
    let id: String
    var displayName: String { id }
    let candidateLimit: Int
    let playouts: Int
    let playoutMoves: Int
    let timeLimit: TimeInterval

    static func kyu8() -> PlayoutOpponent {
        PlayoutOpponent(id: "8k", candidateLimit: 8, playouts: 4, playoutMoves: 90, timeLimit: 1.15)
    }

    static func kyu4() -> PlayoutOpponent {
        PlayoutOpponent(id: "4k", candidateLimit: 10, playouts: 5, playoutMoves: 95, timeLimit: 1.4)
    }

    static func dan1() -> PlayoutOpponent {
        PlayoutOpponent(id: "1d", candidateLimit: 10, playouts: 8, playoutMoves: 100, timeLimit: 1.8)
    }

    func chooseMove(in game: GoGame) -> Move {
        if game.isOver { return .pass }
        let legal = game.legalPoints()
        if legal.isEmpty { return .pass }

        let ordered = legal.map { ($0, orderScore($0, in: game)) }.sorted { $0.1 > $1.1 }
        if shouldPass(game, bestScore: ordered[0].1) { return .pass }

        var candidates: [Point] = []
        func add(_ point: Point) {
            if !candidates.contains(point) { candidates.append(point) }
        }
        if case .play(let point) = HeuristicOpponent(level: .strong).chooseMove(in: game) {
            add(point)
        }
        for point in urgentPoints(legal, in: game) { add(point) }
        for (point, _) in ordered {
            if candidates.count >= candidateLimit { break }
            add(point)
        }
        if candidates.isEmpty { return .play(ordered[0].0) }

        let deadline = Date().addingTimeInterval(timeLimit)
        let me = game.toPlay
        var totals = Array(repeating: 0.0, count: candidates.count)
        var samples = Array(repeating: 0, count: candidates.count)

        // Round-robin so a time cutoff still compares every candidate.
        for _ in 0..<playouts {
            for index in candidates.indices {
                if Date() > deadline && samples[index] > 0 { continue }
                if Date() > deadline && samples.contains(where: { $0 > 0 }) { continue }
                let trial = game.copy()
                guard case .success = trial.play(candidates[index]) else { continue }
                rollout(trial)
                totals[index] += value(of: trial, for: me)
                samples[index] += 1
            }
            if Date() > deadline { break }
        }

        var bestIndex = 0
        var bestValue = -Double.infinity
        for index in candidates.indices where samples[index] > 0 {
            let avg = totals[index] / Double(samples[index])
            if avg > bestValue {
                bestValue = avg
                bestIndex = index
            }
        }
        // Playout noise can skip a capture or a save. Keep those tactics reliable.
        if let urgent = urgentMove(legal, in: game), !isUrgent(candidates[bestIndex], in: game) {
            return .play(urgent)
        }
        return .play(candidates[bestIndex])
    }

    private func isUrgent(_ point: Point, in game: GoGame) -> Bool {
        let trial = game.copy()
        if case .success(let captured) = trial.play(point), captured > 0 { return true }
        for neighbor in game.board.neighbors(of: point) {
            guard game.board.stone(at: neighbor) == game.toPlay,
                  let group = game.board.group(at: neighbor),
                  group.liberties.count == 1,
                  group.liberties.contains(point) else { continue }
            return true
        }
        return false
    }

    private func urgentMove(_ legal: [Point], in game: GoGame) -> Point? {
        var bestCapture: (Point, Int)?
        var bestSave: (Point, Int)?
        for point in legal {
            let trial = game.copy()
            if case .success(let captured) = trial.play(point), captured > 0 {
                if bestCapture == nil || captured > bestCapture!.1 {
                    bestCapture = (point, captured)
                }
            }
            var saved = 0
            for neighbor in game.board.neighbors(of: point) {
                guard game.board.stone(at: neighbor) == game.toPlay,
                      let group = game.board.group(at: neighbor),
                      group.liberties.count == 1,
                      group.liberties.contains(point) else { continue }
                saved = max(saved, group.stones.count)
            }
            if saved > 0, bestSave == nil || saved > bestSave!.1 {
                bestSave = (point, saved)
            }
        }
        if let capture = bestCapture, let save = bestSave {
            return capture.1 >= save.1 ? capture.0 : save.0
        }
        return bestCapture?.0 ?? bestSave?.0
    }

    private func shouldPass(_ game: GoGame, bestScore: Double) -> Bool {
        let empties = game.board.cells.filter { $0 == .empty }.count
        // A negative best score means every legal point is an eye, a self-atari, or worse.
        if bestScore < 0 { return true }
        if game.lastMove == .pass && bestScore < 12 { return true }
        if empties <= (game.size == 9 ? 8 : 18) && bestScore < 6 { return true }
        return false
    }

    private func urgentPoints(_ legal: [Point], in game: GoGame) -> [Point] {
        var points: [Point] = []
        for point in legal {
            let trial = game.copy()
            if case .success(let captured) = trial.play(point), captured > 0 {
                points.append(point)
                continue
            }
            for neighbor in game.board.neighbors(of: point) {
                guard game.board.stone(at: neighbor) == game.toPlay,
                      let group = game.board.group(at: neighbor),
                      group.liberties.count == 1,
                      group.liberties.contains(point) else { continue }
                points.append(point)
                break
            }
        }
        return points
    }

    private func rollout(_ game: GoGame) {
        let bot = HeuristicOpponent(level: .strong)
        let limit = game.size == 9 ? playoutMoves : min(playoutMoves, 32)
        var steps = 0
        while !game.isOver && steps < limit {
            switch bot.chooseMove(in: game) {
            case .play(let p):
                if case .failure = game.play(p) { game.pass() }
            case .pass:
                game.pass()
            case .resign:
                game.resign()
            }
            steps += 1
        }
    }

    private func value(of game: GoGame, for me: Stone) -> Double {
        if case .resignation(let winner) = game.ending {
            return winner == me ? 200 : -200
        }
        if game.isOver, let score = game.score {
            return me == .black ? score.blackTotal - score.whiteTotal : score.whiteTotal - score.blackTotal
        }
        let score = settledScore(game)
        return me == .black ? score.0 - score.1 : score.1 - score.0
    }

    private func settledScore(_ game: GoGame) -> (Double, Double) {
        var board = game.board
        var changed = true
        while changed {
            changed = false
            for group in board.allGroups() where group.liberties.count <= 1 {
                for stone in group.stones {
                    board.setStone(.empty, at: stone)
                }
                changed = true
            }
        }
        let area = Scoring.areaScore(board: board, komi: game.komi)
        return (area.blackTotal, area.whiteTotal)
    }

    private func orderScore(_ point: Point, in game: GoGame) -> Double {
        let trial = game.copy()
        guard case .success(let captured) = trial.play(point) else { return -1000 }
        var value = Double(captured) * 30
        if let group = trial.board.group(at: point) {
            value += Double(min(group.liberties.count, 5))
            if group.liberties.count == 1 && captured == 0 { value -= 25 }
        }
        for neighbor in game.board.neighbors(of: point) {
            guard game.board.stone(at: neighbor) == game.toPlay,
                  let group = game.board.group(at: neighbor),
                  group.liberties.count == 1,
                  group.liberties.contains(point) else { continue }
            value += 16 + Double(group.stones.count)
        }
        let size = game.size
        let edge = min(point.x, point.y, size - 1 - point.x, size - 1 - point.y)
        if game.moveCount < (size == 9 ? 12 : 28) {
            if edge == 0 { value -= 8 }
            else if edge >= 2 && edge <= 3 { value += 4 }
        }
        return value
    }
}
