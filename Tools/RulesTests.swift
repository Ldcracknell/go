import Foundation

private final class StubOpponent: GoOpponent {
    let id = "stub"
    let displayName = "12k"
    private let gate: DispatchSemaphore?
    private let reply: (GoGame) -> Move
    private(set) var asked = 0

    init(gate: DispatchSemaphore? = nil, _ reply: @escaping (GoGame) -> Move) {
        self.gate = gate
        self.reply = reply
    }

    func chooseMove(in game: GoGame) -> Move {
        gate?.wait()
        asked += 1
        return reply(game)
    }
}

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

        // Move history snapshots and GameSession back/forward review.
        do {
            let session = GameSession(setup: GameSetup(size: 9, mode: .twoPlayers))
            check("initial cannot step back", !session.canStepBack)
            check("initial cannot step forward", !session.canStepForward)
            check("initial can move", session.canHumanMove)

            // Play a ko sequence so we can verify ko, captures, and turn order survive stepping.
            session.tap(Point(x: 1, y: 2)) // 1: B
            session.tap(Point(x: 2, y: 2)) // 2: W
            session.tap(Point(x: 2, y: 1)) // 3: B
            session.tap(Point(x: 3, y: 1)) // 4: W
            session.tap(Point(x: 2, y: 3)) // 5: B
            session.tap(Point(x: 3, y: 3)) // 6: W
            session.tap(Point(x: 8, y: 0)) // 7: B
            session.tap(Point(x: 4, y: 2)) // 8: W
            session.tap(Point(x: 3, y: 2)) // 9: B captures W at (2,2)

            check("latest move index is 9", session.latestMoveIndex == 9)
            check("at latest can step back", session.canStepBack)
            check("at latest cannot step forward", !session.canStepForward)
            check("live black captures is 1", session.displayedCapturedByBlack == 1)
            check("live white to play", session.game.toPlay == .white)

            // Step back one move (before capture).
            session.stepBack()
            check("viewing move 8", session.displayedMoveIndex == 8 && session.isViewingHistory)
            check("past board is read-only", !session.canHumanMove)
            check("both arrows enabled in middle", session.canStepBack && session.canStepForward)
            check("past board still has white at (2,2)", session.board.stone(at: Point(x: 2, y: 2)) == .white)
            check("past captures before capture is 0", session.displayedCapturedByBlack == 0)
            check("real game captures unchanged", session.game.capturedByBlack == 1)
            check("past status shows move number", session.displayStatus == "Move 8 of 9")

            // Tapping or passing in the past must be ignored.
            session.tap(Point(x: 0, y: 0))
            session.pass()
            check("tap and pass ignored in history", session.game.moveCount == 9 && session.game.board.stone(at: Point(x: 0, y: 0)) == .empty)

            // Step all the way back to move 0.
            for _ in 0..<8 {
                session.stepBack()
            }
            check("at start move 0", session.displayedMoveIndex == 0)
            check("back disabled at start", !session.canStepBack)
            check("forward enabled at start", session.canStepForward)
            check("start board is empty", session.board.count(.black) == 0 && session.board.count(.white) == 0)
            check("start last point is nil", session.displayedLastPoint == nil)

            // Step all the way forward back to latest.
            for _ in 0..<9 {
                session.stepForward()
            }
            check("returned to live", !session.isViewingHistory && !session.canStepForward && session.canStepBack)
            check("can move again at latest", session.canHumanMove)
            check("turn order preserved (white)", session.game.toPlay == .white)
            check("captures restored at latest", session.displayedCapturedByBlack == 1)

            // Ko recapture must still be illegal after viewing history.
            session.tap(Point(x: 2, y: 2))
            check("ko still enforced after history review", session.game.moveCount == 9 && session.game.toPlay == .white)

            // Pass creates a history snapshot and shows pass info when viewed.
            session.pass() // 10: W passes
            session.tap(Point(x: 0, y: 0)) // 11: B plays
            session.stepBack()
            check("pass snapshot has nil lastPoint", session.displayedLastPoint == nil)
            check("pass snapshot status notes pass", session.displayStatus == "Move 10 of 11  White passed")
            session.stepForward()
            check("back to latest move 11", !session.isViewingHistory && session.displayedLastPoint == Point(x: 0, y: 0))

            // Jumping back to latest from an earlier move restores live play without placing a stone.
            session.stepBack()
            session.stepBack()
            session.stepBack()
            check("stepped back to move 8", session.isViewingHistory && session.displayedMoveIndex == 8)
            session.returnToLatest()
            check("returnToLatest restores live board without moving", !session.isViewingHistory && session.displayedMoveIndex == 11 && session.game.moveCount == 11 && session.canHumanMove)
        }

        // UI labels and per-player pass controls for AI vs two-player tabletop layouts.
        do {
            let aiSession = GameSession(setup: GameSetup(size: 19, mode: .ai(.search(SearchPreset.kyu12.settings))))
            defer { aiSession.cancelAI() }
            check("AI mode flag is false for twoPlayers", !aiSession.isTwoPlayers)
            check("AI label omits board size", aiSession.opponentLabel == "12k" && aiSession.title == "12k")

            let twoP = GameSession(setup: GameSetup(size: 9, mode: .twoPlayers))
            check("two-player mode flag is true", twoP.isTwoPlayers)
            check("two-player has no AI label", twoP.opponentLabel == nil && twoP.title.isEmpty)
            check("black can pass on black turn", twoP.canPass(for: .black) && !twoP.canPass(for: .white))
            check("white pass ignored on black turn", {
                twoP.pass(for: .white)
                return twoP.game.moveCount == 0 && twoP.game.toPlay == .black
            }())

            twoP.tap(Point(x: 4, y: 4)) // B plays
            check("white can pass on white turn", !twoP.canPass(for: .black) && twoP.canPass(for: .white))
            twoP.stepBack()
            check("neither player can pass while viewing history", !twoP.canPass(for: .black) && !twoP.canPass(for: .white))
            check("both sides show history move text", twoP.twoPlayerStatus(for: .black) == "Move 0 of 1" && twoP.twoPlayerStatus(for: .white) == "Move 0 of 1")
            twoP.stepForward()
            twoP.pass(for: .white)
            check("white pass advances turn to black", twoP.game.toPlay == .black && twoP.twoPlayerStatus(for: .black) == "Black to play · White passed")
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

        // GameMemory persists and replays moves, ko, passes, endings, and clears damaged saves.
        do {
            let suiteName = "local.liams.go.gamememory.test.\(UUID().uuidString)"
            let defaults = UserDefaults(suiteName: suiteName)!
            defer { defaults.removePersistentDomain(forName: suiteName) }

            func reload(_ game: GoGame) -> GoGame? {
                GameMemory.save(game, to: defaults)
                guard let loaded = GameMemory.load(size: game.size, from: defaults) else { return nil }
                check("GameMemory snapshots match", loaded.snapshots == game.snapshots)
                check("GameMemory moveHistory matches", loaded.moveHistory == game.moveHistory)
                check("GameMemory toPlay matches", loaded.toPlay == game.toPlay)
                check("GameMemory ending matches", loaded.ending == game.ending)
                check("GameMemory resultText matches", loaded.resultText() == game.resultText())
                return loaded
            }

            check("GameMemory empty initially", GameMemory.load(size: 9, from: defaults) == nil)
            let empty19 = reload(GoGame(size: 19))
            check("GameMemory empty game round-trips", empty19?.moveCount == 0)
            GameMemory.clear(from: defaults)
            check("GameMemory clear removes save", GameMemory.load(size: 19, from: defaults) == nil)

            // Ko and captures survive replay.
            let koGame = GoGame(size: 9)
            for (x, y) in [(1, 2), (2, 2), (2, 1), (3, 1), (2, 3), (3, 3), (8, 0), (4, 2), (3, 2)] {
                _ = koGame.play(Point(x: x, y: y))
            }
            if let loadedKo = reload(koGame) {
                check("GameMemory restores captures", loadedKo.capturedByBlack == 1)
                check("GameMemory restores ko", loadedKo.play(Point(x: 2, y: 2)) == .failure(.ko))
            } else {
                check("GameMemory restores ko game", false)
            }

            // Passes and finished games (two passes & resignation) survive replay.
            let passed = GoGame(size: 9)
            _ = passed.play(Point(x: 4, y: 4))
            passed.pass()
            if let loadedPassed = reload(passed) {
                loadedPassed.pass()
                check("GameMemory restores earlier pass", loadedPassed.isOver)
                check("GameMemory restores two-pass finish", reload(loadedPassed)?.isOver == true)
            } else {
                check("GameMemory restores passed game", false)
            }

            let resigned = GoGame(size: 9)
            _ = resigned.play(Point(x: 4, y: 4))
            resigned.resign()
            check("GameMemory restores resignation", reload(resigned)?.isOver == true)

            // Damaged saved moves are ignored and cleared.
            for bad in ["4,4 4,4", "9,0", "4", "4,x", "1,2,3", "4,,4", "pass pass 1,1", "resign pass"] {
                defaults.set(bad, forKey: GameMemory.movesKey)
                let loaded = GameMemory.load(size: 9, from: defaults)
                check("GameMemory ignores damaged '\(bad)'", loaded == nil && defaults.string(forKey: GameMemory.movesKey) == nil)
            }
        }

        // Resumed GameSession asks KataGo for a pending White move and notifies onGameChange.
        do {
            let resumedGame = GoGame(size: 9)
            _ = resumedGame.play(Point(x: 4, y: 4)) // Black played; White (AI) to move.
            let gate = DispatchSemaphore(value: 0)
            let stub = StubOpponent(gate: gate) { _ in .play(Point(x: 0, y: 0)) }
            let callbackQueue = DispatchQueue(label: "local.liams.go.test.callback")
            let done = DispatchSemaphore(value: 0)
            var savedCounts: [Int] = []

            let session = GameSession(
                setup: GameSetup(size: 9, mode: .ai(.humanRank(.k12))),
                game: resumedGame,
                opponent: stub,
                callbackQueue: callbackQueue,
                onGameChange: { updated in
                    savedCounts.append(updated.moveCount)
                    done.signal()
                }
            )
            defer { session.cancelAI() }

            check("resumed AI status is opponent turn", session.status == "12k to play")
            check("resumed AI blocks human while thinking", !session.canHumanMove)
            gate.signal()
            let waited = done.wait(timeout: .now() + 2.0)
            check("resumed AI replied and saved", waited == .success && savedCounts == [2] && stub.asked == 1)
            check("resumed AI placed white stone", session.board.stone(at: Point(x: 0, y: 0)) == .white)

            let blackStub = StubOpponent { _ in .pass }
            let blackTurn = GameSession(
                setup: GameSetup(size: 9, mode: .ai(.humanRank(.k12))),
                game: session.game,
                opponent: blackStub,
                callbackQueue: callbackQueue
            )
            defer { blackTurn.cancelAI() }
            check("resumed Black turn allows human move", blackTurn.canHumanMove && blackTurn.canStepBack)
            check("resumed Black turn does not ask AI", blackStub.asked == 0)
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
