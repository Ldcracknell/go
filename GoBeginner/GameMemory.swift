import Foundation

/// Persists the game in progress so it survives the app being closed. Only the moves are stored,
/// and replaying them rebuilds the board, captures, ko/superko state, history snapshots, and score.
/// Board size and opponent come from `MenuMemory`.
enum GameMemory {
    static let movesKey = "game.moves"
    private static let passToken = "pass"
    private static let resignToken = "resign"

    static func save(_ game: GoGame, to defaults: UserDefaults = .standard) {
        var moves = game.moveHistory.map { $0.move }
        if let ending = game.ending, case .resignation = ending {
            moves.append(.resign)
        }
        let encoded = moves.map(encode).joined(separator: " ")
        defaults.set(encoded, forKey: movesKey)
    }

    static func clear(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: movesKey)
    }

    /// Returns the saved game, or `nil` if there is none or it does not replay as a legal game.
    /// Clears unreplayable data from `defaults` so it is not re-parsed on future launches.
    static func load(size: Int, from defaults: UserDefaults = .standard) -> GoGame? {
        guard let moves = defaults.string(forKey: movesKey) else { return nil }
        guard let game = replay(size: size, moves: moves) else {
            clear(from: defaults)
            return nil
        }
        return game
    }

    private static func replay(size: Int, moves: String) -> GoGame? {
        guard size == 9 || size == 19 else { return nil }
        let game = GoGame(size: size)
        for token in moves.split(separator: " ") {
            if game.isOver { return nil }
            switch String(token) {
            case passToken:
                game.pass()
            case resignToken:
                game.resign()
            default:
                guard let point = decodePoint(token) else { return nil }
                if case .failure = game.play(point) { return nil }
            }
        }
        return game
    }

    private static func encode(_ move: Move) -> String {
        switch move {
        case .play(let point):
            return "\(point.x),\(point.y)"
        case .pass:
            return passToken
        case .resign:
            return resignToken
        }
    }

    private static func decodePoint(_ token: Substring) -> Point? {
        let parts = token.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2, let x = Int(parts[0]), let y = Int(parts[1]) else { return nil }
        return Point(x: x, y: y)
    }
}
