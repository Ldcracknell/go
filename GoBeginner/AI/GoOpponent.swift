import Foundation

/// A local Go opponent. New levels are added by listing them in `OpponentLevel`.
protocol GoOpponent {
    var id: String { get }
    var displayName: String { get }

    func chooseMove(in game: GoGame) -> Move
}

enum OpponentLevel: String, CaseIterable, Identifiable {
    case kyu12

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kyu12: return "12k"
        }
    }

    func makeOpponent() -> GoOpponent {
        switch self {
        case .kyu12:
            return HeuristicOpponent(level: .strong)
        }
    }

    /// Restores a saved menu rank. Removed ranks fall back to 12k.
    static func restored(from stored: String?) -> OpponentLevel {
        switch stored {
        case "12k", "kyu12", "strong":
            return .kyu12
        default:
            return .kyu12
        }
    }
}

enum PlayMode: Equatable {
    case ai(OpponentLevel)
    case twoPlayers
}

struct GameSetup: Equatable {
    var size: Int
    var mode: PlayMode
}

enum MenuMemory {
    static let modeKey = "menu.mode"
    static let levelKey = "menu.level"
    static let sizeKey = "menu.boardSize"

    static func load() -> (twoPlayers: Bool, level: OpponentLevel, boardSize: Int) {
        let defaults = UserDefaults.standard
        let twoPlayers = defaults.string(forKey: modeKey) == "twoPlayers"
        let level = OpponentLevel.restored(from: defaults.string(forKey: levelKey))
        let storedSize = defaults.integer(forKey: sizeKey)
        let boardSize = storedSize == 19 ? 19 : 9
        return (twoPlayers, level, boardSize)
    }

    static func save(twoPlayers: Bool, level: OpponentLevel, boardSize: Int) {
        let defaults = UserDefaults.standard
        defaults.set(twoPlayers ? "twoPlayers" : "ai", forKey: modeKey)
        defaults.set(level.displayName, forKey: levelKey)
        defaults.set(boardSize == 19 ? 19 : 9, forKey: sizeKey)
    }
}
