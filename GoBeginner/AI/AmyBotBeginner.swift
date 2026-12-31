import Foundation

/// Local stand-in for OGS amybot-beginner.
///
/// The real bot is a closed TensorFlow network run by siimphh. Public notes say
/// it is calibrated around beginner strength, uses reduced reading, and injects
/// noise into its evaluations. This opponent copies that *behavior*: shallow
/// tactics, noisy move choice, missed atari, weak life-and-death, and occasional
/// resignation. It is not the original engine.
struct AmyBotBeginner: GoOpponent {
    let id = "amybot-beginner"
    let displayName = "amybot-beginner"
    let rankLabel = "25k"

    func chooseMove(in game: GoGame) -> Move {
        if game.isOver { return .pass }

        if shouldResign(game) {
            return .resign
        }

        let legal = game.legalPoints()
        if legal.isEmpty {
            return .pass
        }

        let opponentPassed = game.lastMove == .pass
        let scored = legal.map { point -> (Point, Double) in
            (point, noisyScore(of: point, in: game))
        }
        .sorted { $0.1 > $1.1 }

        if opponentPassed && shouldPassAfterOpponentPass(game: game, bestScore: scored.first?.1 ?? 0) {
            return .pass
        }

        if shouldPassLateGame(game: game, bestScore: scored.first?.1 ?? 0) {
            return .pass
        }

        // Beginner noise: sometimes ignore the ranking and pick a random legal point.
        if Double.random(in: 0..<1) < 0.14 {
            if let randomPoint = legal.randomElement() {
                return .play(randomPoint)
            }
        }

        // Sometimes miss a hanging capture or an atari defense.
        if Double.random(in: 0..<1) < 0.22, scored.count > 3 {
            let sloppyIndex = Int.random(in: 1..<min(6, scored.count))
            return .play(scored[sloppyIndex].0)
        }

        return .play(scored[0].0)
    }

    private func noisyScore(of point: Point, in game: GoGame) -> Double {
        var score = baseScore(of: point, in: game)
        // Matches the public note that amybot-beginner injects noise into evaluation.
        score += Double.random(in: -16...16)
        return score
    }

    private func baseScore(of point: Point, in game: GoGame) -> Double {
        let color = game.toPlay
        let board = game.board
        var score = 0.0

        let trial = game.copy()
        let playResult = trial.play(point)
        guard case .success(let captured) = playResult else {
            return -1000
        }

        if captured > 0 {
            // Often takes hanging stones, but not as reliably as a stronger bot.
            score += Double(captured) * 18
        }

        if let group = trial.board.group(at: point) {
            score += Double(min(group.liberties.count, 4)) * 1.4
            if group.liberties.count == 1 && captured == 0 {
                score -= 22
            }
        }

        score += atariPressure(after: trial, at: point, color: color)
        score += saveBonus(before: game, at: point, color: color)
        score += shapeAndOpening(point: point, game: game, board: board)
        score += locality(point: point, game: game)

        if isOwnEye(point, board: board, color: color) {
            score -= 28
        }

        if fillsDameOrOwnTerritory(point, board: board, color: color) && game.moveCount > game.size * 2 {
            score -= 8
        }

        return score
    }

    private func atariPressure(after trial: GoGame, at point: Point, color: Stone) -> Double {
        var bonus = 0.0
        for neighbor in trial.board.neighbors(of: point) {
            guard trial.board.stone(at: neighbor) == color.opponent,
                  let group = trial.board.group(at: neighbor) else { continue }
            if group.liberties.count == 1 {
                bonus += 7 + Double(group.stones.count)
            }
        }
        return bonus
    }

    private func saveBonus(before game: GoGame, at point: Point, color: Stone) -> Double {
        var bonus = 0.0
        // Beginners often miss atari. Drop the save bonus some of the time.
        let noticesAtari = Double.random(in: 0..<1) > 0.38
        guard noticesAtari else { return 0 }

        for neighbor in game.board.neighbors(of: point) {
            guard game.board.stone(at: neighbor) == color,
                  let group = game.board.group(at: neighbor),
                  group.liberties.count == 1,
                  group.liberties.contains(point) else { continue }
            bonus += 12 + Double(group.stones.count) * 1.5
        }
        return bonus
    }

    private func shapeAndOpening(point: Point, game: GoGame, board: GoBoard) -> Double {
        var score = 0.0
        let size = board.size
        let edgeDistance = min(point.x, point.y, size - 1 - point.x, size - 1 - point.y)
        let openingLimit = size == 9 ? 8 : 24

        if game.moveCount < openingLimit {
            if edgeDistance == 0 {
                score -= 10
            } else if edgeDistance == 1 {
                score -= 3
            } else if edgeDistance == 2 || edgeDistance == 3 {
                score += 4
            }

            if isStarPoint(point, size: size) {
                score += 6
            }
            if point.x == size / 2 && point.y == size / 2 {
                score += size == 9 ? 5 : 2
            }
        } else if edgeDistance == 0 {
            score -= 1.5
        }

        var nearby = 0
        for y in max(0, point.y - 2)...min(size - 1, point.y + 2) {
            for x in max(0, point.x - 2)...min(size - 1, point.x + 2) {
                if board.stone(at: Point(x: x, y: y)) != .empty {
                    nearby += 1
                }
            }
        }
        if nearby == 0 && game.moveCount >= openingLimit {
            score -= 2
        }

        return score
    }

    private func locality(point: Point, game: GoGame) -> Double {
        guard let last = game.lastPoint else { return 0 }
        let dist = abs(point.x - last.x) + abs(point.y - last.y)
        if dist == 1 { return 5 }
        if dist == 2 { return 2.5 }
        if dist <= 4 { return 0.5 }
        return -1
    }

    private func isStarPoint(_ point: Point, size: Int) -> Bool {
        let stars: [Int]
        if size == 9 {
            stars = [2, 4, 6]
        } else {
            stars = [3, 9, 15]
        }
        return stars.contains(point.x) && stars.contains(point.y)
    }

    private func isOwnEye(_ point: Point, board: GoBoard, color: Stone) -> Bool {
        let neighbors = board.neighbors(of: point)
        guard neighbors.count >= 2 else { return false }
        return neighbors.allSatisfy { board.stone(at: $0) == color }
    }

    private func fillsDameOrOwnTerritory(_ point: Point, board: GoBoard, color: Stone) -> Bool {
        let neighbors = board.neighbors(of: point)
        let own = neighbors.filter { board.stone(at: $0) == color }.count
        let opp = neighbors.filter { board.stone(at: $0) == color.opponent }.count
        return own >= 2 && opp == 0
    }

    private func shouldPassAfterOpponentPass(game: GoGame, bestScore: Double) -> Bool {
        if hasUrgentCaptureOrSave(game) && Double.random(in: 0..<1) > 0.3 {
            return false
        }
        if bestScore < 10 {
            return true
        }
        return game.moveCount > game.size * game.size / 3
    }

    private func shouldPassLateGame(game: GoGame, bestScore: Double) -> Bool {
        let empties = game.board.cells.filter { $0 == .empty }.count
        let late = empties < (game.size == 9 ? 12 : 40)
        if late && bestScore < 4 {
            return true
        }
        if empties < (game.size == 9 ? 6 : 18) && bestScore < 8 {
            return true
        }
        return false
    }

    private func hasUrgentCaptureOrSave(_ game: GoGame) -> Bool {
        for point in game.legalPoints() {
            let trial = game.copy()
            if case .success(let captured) = trial.play(point), captured > 0 {
                return true
            }
            for neighbor in game.board.neighbors(of: point) {
                if game.board.stone(at: neighbor) == game.toPlay,
                   let group = game.board.group(at: neighbor),
                   group.liberties.count == 1 {
                    return true
                }
            }
        }
        return false
    }

    private func shouldResign(_ game: GoGame) -> Bool {
        let minMoves = game.size == 9 ? 28 : 70
        guard game.moveCount >= minMoves else { return false }

        let estimate = Scoring.areaScore(board: game.board, komi: game.komi)
        let behind: Double
        if game.toPlay == .white {
            behind = estimate.blackTotal - estimate.whiteTotal
        } else {
            behind = estimate.whiteTotal - estimate.blackTotal
        }
        let threshold = game.size == 9 ? 18.0 : 45.0
        // Resigns somewhat aggressively when the crude count looks lost, matching
        // the maintainer's description. Confusion/noise means it sometimes plays on.
        if behind >= threshold && Double.random(in: 0..<1) < 0.55 {
            return true
        }
        if behind >= threshold * 1.6 {
            return true
        }
        return false
    }
}
