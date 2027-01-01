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
            check("move history count", game.moveHistory.count == 3)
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

        // Capture into corner with no initial liberty is legal.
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

        // Strength catalog coverage: all 29 human ranks, 29 preaz ranks, 224 pro years.
        do {
            check("29 human ranks (20k..9d)", HumanRank.allCases.count == 29)
            check("first rank is 20k", HumanRank.allCases.first == .k20)
            check("last rank is 9d", HumanRank.allCases.last == .d9)
            check("224 pro years (1800..2023)", OpponentStrength.allProYears.count == 224)

            for rank in HumanRank.allCases {
                let modern = "rank_\(rank.rawValue)"
                let preaz = "preaz_\(rank.rawValue)"
                check("valid \(modern)", modern.withCString { katago_is_valid_human_profile($0) })
                check("valid \(preaz)", preaz.withCString { katago_is_valid_human_profile($0) })
            }
            for year in [1800, 1850, 1950, 2020, 2021, 2023] {
                let pro = "proyear_\(year)"
                check("valid \(pro)", pro.withCString { katago_is_valid_human_profile($0) })
            }
        }

        // MenuMemory round-trip persists every strength mode.
        do {
            let suiteName = "local.liams.go.test.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName)!
            defer { defaults.removePersistentDomain(forName: suiteName) }

            let saved = MenuSelection(
                twoPlayers: false,
                style: .proYear,
                humanRank: .k5,
                preAZRank: .d3,
                proYear: 1850,
                search: SearchSettings(visits: 120, randomness: 0.25, timeLimit: 4.5),
                boardSize: 19
            )
            MenuMemory.save(saved, to: defaults)
            let loaded = MenuMemory.load(from: defaults)
            check("MenuMemory round-trip", loaded == saved)
        }

        // KataGo legal replies across Human rank, Pre-AZ rank, Pro year, and custom Visits & randomness.
        do {
            let samples: [OpponentStrength] = [
                .humanRank(.k20),
                .humanRank(.k5),
                .humanRank(.d9),
                .preAZRank(.k10),
                .preAZRank(.d1),
                .proYear(1850),
                .proYear(2023),
                .search(SearchPreset.kyu12.settings),
                .search(SearchPreset.dan1.settings),
                .search(SearchSettings(visits: 100, randomness: 0.0, timeLimit: 3.0))
            ]

            for strength in samples {
                let bot = strength.makeOpponent()
                let g9 = GoGame(size: 9)
                _ = g9.play(Point(x: 4, y: 4))
                bot.resetGame()
                switch bot.chooseMove(in: g9) {
                case .play(let p):
                    check("9x9 \(bot.displayName) legal", g9.isLegal(p))
                case .pass, .resign:
                    check("9x9 \(bot.displayName) legal", false)
                }

                let g19 = GoGame(size: 19)
                _ = g19.play(Point(x: 3, y: 3))
                _ = g19.play(Point(x: 15, y: 15))
                _ = g19.play(Point(x: 15, y: 3))
                bot.resetGame()
                let started = Date()
                switch bot.chooseMove(in: g19) {
                case .play(let p):
                    check("19x19 \(bot.displayName) legal", g19.isLegal(p))
                case .pass, .resign:
                    check("19x19 \(bot.displayName) legal", false)
                }
                let elapsed = Date().timeIntervalSince(started)
                check("19x19 \(bot.displayName) under 4s (\(String(format: "%.2f", elapsed))s)", elapsed < 4.0)
            }
        }

        if failures > 0 {
            print("\(failures) failure(s)")
            exit(1)
        }
        print("All tests passed")
    }
}
