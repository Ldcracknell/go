import Foundation

@main
struct RulesTests {
    static func main() {
        var failures = 0

        func check(_ name: String, _ condition: Bool) {
            if condition {
                print("PASS \(name)")
            } else {
                print("FAIL \(name)")
                failures += 1
            }
        }

        // Capture a single stone.
        do {
            let game = GoGame(size: 9, komi: 0)
            _ = game.play(Point(x: 1, y: 0)) // B
            _ = game.play(Point(x: 0, y: 0)) // W
            _ = game.play(Point(x: 0, y: 1)) // B
            check("single stone captured", game.board.stone(at: Point(x: 0, y: 0)) == .empty)
            check("black capture count", game.capturedByBlack == 1)
        }

        // Suicide is illegal.
        do {
            let game = GoGame(size: 9, komi: 0)
            _ = game.play(Point(x: 1, y: 0)) // B
            _ = game.play(Point(x: 8, y: 8)) // W
            _ = game.play(Point(x: 0, y: 1)) // B
            let suicide = game.play(Point(x: 0, y: 0)) // W suicide
            check("suicide rejected", suicide == .failure(.suicide))
            check("suicide point empty", game.board.stone(at: Point(x: 0, y: 0)) == .empty)
        }

        // Capture that fills what would otherwise be suicide is legal.
        do {
            let game = GoGame(size: 9, komi: 0)
            _ = game.play(Point(x: 0, y: 1)) // B
            _ = game.play(Point(x: 1, y: 0)) // W
            _ = game.play(Point(x: 8, y: 8)) // B
            _ = game.play(Point(x: 0, y: 0)) // W
            _ = game.play(Point(x: 1, y: 1)) // B
            _ = game.play(Point(x: 8, y: 7)) // W
            let snap = game.play(Point(x: 0, y: 1)) // illegal occupied
            check("occupied rejected", snap == .failure(.occupied))
        }

        // Simple ko.
        do {
            let g = GoGame(size: 9, komi: 0)
            _ = g.play(Point(x: 1, y: 2)) // B
            _ = g.play(Point(x: 2, y: 2)) // W
            _ = g.play(Point(x: 2, y: 1)) // B
            _ = g.play(Point(x: 3, y: 1)) // W
            _ = g.play(Point(x: 2, y: 3)) // B
            _ = g.play(Point(x: 3, y: 3)) // W
            _ = g.play(Point(x: 8, y: 0)) // B dummy
            _ = g.play(Point(x: 4, y: 2)) // W
            _ = g.play(Point(x: 3, y: 2)) // B captures W at 2,2
            check("ko capture happened", g.board.stone(at: Point(x: 2, y: 2)) == .empty)
            let recapture = g.play(Point(x: 2, y: 2)) // W immediate recapture
            check("ko recapture rejected", recapture == .failure(.ko) || recapture == .failure(.superko))
            check("ko stone still black", g.board.stone(at: Point(x: 3, y: 2)) == .black)
        }

        // A move with no liberty of its own is legal if it captures.
        do {
            let g = GoGame(size: 9, komi: 0)
            _ = g.play(Point(x: 1, y: 0)) // B
            _ = g.play(Point(x: 2, y: 0)) // W
            _ = g.play(Point(x: 0, y: 1)) // B
            _ = g.play(Point(x: 0, y: 2)) // W
            _ = g.play(Point(x: 8, y: 8)) // B
            _ = g.play(Point(x: 1, y: 1)) // W
            _ = g.play(Point(x: 8, y: 7)) // B
            let snap = g.play(Point(x: 0, y: 0)) // W captures B at (1,0) and (0,1)
            check("capture into corner is legal", snap == .success(2))
            check("corner stone placed", g.board.stone(at: Point(x: 0, y: 0)) == .white)
            check("captured black stones removed", g.board.stone(at: Point(x: 1, y: 0)) == .empty && g.board.stone(at: Point(x: 0, y: 1)) == .empty)
        }

        // Two passes end the game and produce a score.
        do {
            let game = GoGame(size: 9, komi: 7.5)
            _ = game.play(Point(x: 2, y: 2))
            game.pass()
            game.pass()
            check("two passes end game", game.isOver)
            check("score exists", game.score != nil)
        }

        // Occupied point illegal.
        do {
            let game = GoGame(size: 9)
            _ = game.play(Point(x: 4, y: 4))
            let again = game.play(Point(x: 4, y: 4))
            check("occupied white move rejected", again == .failure(.occupied))
        }

        // AI returns a legal move on empty boards.
        do {
            let bots: [GoOpponent] = [
                HeuristicOpponent(level: .strong),
                PlayoutOpponent.kyu8(),
                PlayoutOpponent.kyu4(),
                PlayoutOpponent.dan1()
            ]
            for bot in bots {
                let g9 = GoGame(size: 9)
                let g19 = GoGame(size: 19)
                switch bot.chooseMove(in: g9) {
                case .play(let p):
                    check("9x9 \(bot.displayName) opening legal", g9.isLegal(p))
                case .pass, .resign:
                    check("9x9 \(bot.displayName) opening legal", false)
                }
                switch bot.chooseMove(in: g19) {
                case .play(let p):
                    check("19x19 \(bot.displayName) opening legal", g19.isLegal(p))
                case .pass, .resign:
                    check("19x19 \(bot.displayName) opening legal", false)
                }
            }
        }

        // AI can finish a short random 9x9 playout without illegal moves.
        do {
            let bots: [GoOpponent] = [
                HeuristicOpponent(level: .strong)
            ]
            for bot in bots {
                let game = GoGame(size: 9)
                var illegal = false
                for _ in 0..<80 {
                    if game.isOver { break }
                    if game.toPlay == .black {
                        let legal = game.legalPoints()
                        if legal.isEmpty || Double.random(in: 0..<1) < 0.08 {
                            game.pass()
                        } else if case .failure = game.play(legal.randomElement()!) {
                            illegal = true
                            break
                        }
                    } else {
                        switch bot.chooseMove(in: game) {
                        case .play(let p):
                            if case .failure = game.play(p) {
                                illegal = true
                            }
                        case .pass:
                            game.pass()
                        case .resign:
                            game.resign()
                        }
                    }
                    if illegal { break }
                }
                check("\(bot.displayName) playout stays legal", !illegal)
            }
        }

        // 12k and the stronger levels take a hanging stone.
        do {
            let bots: [GoOpponent] = [
                HeuristicOpponent(level: .strong),
                PlayoutOpponent.kyu8(),
                PlayoutOpponent.kyu4(),
                PlayoutOpponent.dan1()
            ]
            for bot in bots {
                let game = GoGame(size: 9)
                _ = game.play(Point(x: 0, y: 0)) // B
                _ = game.play(Point(x: 1, y: 0)) // W
                _ = game.play(Point(x: 4, y: 4)) // B
                // White to play. Black at (0,0) has one liberty, at (0,1).
                check("\(bot.displayName) capture fixture", game.toPlay == .white && game.board.stone(at: Point(x: 0, y: 0)) == .black)
                switch bot.chooseMove(in: game) {
                case .play(let point):
                    check("\(bot.displayName) takes hanging stone", point == Point(x: 0, y: 1))
                case .pass, .resign:
                    check("\(bot.displayName) takes hanging stone", false)
                }
            }
        }

        // Strong answers a 19x19 position quickly enough to play on the phone.
        do {
            let game = GoGame(size: 19)
            _ = game.play(Point(x: 3, y: 3))
            _ = game.play(Point(x: 15, y: 15))
            _ = game.play(Point(x: 15, y: 3))
            let bots: [GoOpponent] = [
                HeuristicOpponent(level: .strong),
                PlayoutOpponent.kyu8(),
                PlayoutOpponent.kyu4(),
                PlayoutOpponent.dan1()
            ]
            for bot in bots {
                let started = Date()
                let move = bot.chooseMove(in: game)
                let elapsed = Date().timeIntervalSince(started)
                switch move {
                case .play(let point):
                    check("\(bot.displayName) 19x19 reply legal", game.isLegal(point))
                case .pass, .resign:
                    check("\(bot.displayName) 19x19 reply legal", false)
                }
                check("\(bot.displayName) 19x19 reply under 2s (\(String(format: "%.2f", elapsed))s)", elapsed < 2)
            }
        }

        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("All tests passed")
    }
}
