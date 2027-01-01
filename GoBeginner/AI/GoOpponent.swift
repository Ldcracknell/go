import Foundation

/// A local Go opponent. New levels are added by listing them in `OpponentLevel`.
protocol GoOpponent {
    var id: String { get }
    var displayName: String { get }

    func prepare()
    func resetGame()
    func cancel()
    func chooseMove(in game: GoGame) -> Move
}

extension GoOpponent {
    func prepare() {}
    func resetGame() {}
    func cancel() {}
}

enum OpponentLevel: String, CaseIterable, Identifiable {
    case kyu12
    case kyu8
    case kyu4
    case dan1

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kyu12: return "12k"
        case .kyu8: return "8k"
        case .kyu4: return "4k"
        case .dan1: return "1d"
        }
    }

    var kataGoSkillLevel: KataGoSkillLevel {
        switch self {
        case .kyu12: return KATAGO_LEVEL_12K
        case .kyu8: return KATAGO_LEVEL_8K
        case .kyu4: return KATAGO_LEVEL_4K
        case .dan1: return KATAGO_LEVEL_1D
        }
    }

    func makeOpponent() -> GoOpponent {
        KataGoOpponent(level: self)
    }

    /// Restores a saved menu rank. Removed ranks fall back to 12k.
    static func restored(from stored: String?) -> OpponentLevel {
        switch stored {
        case "12k", "kyu12", "strong":
            return .kyu12
        case "8k", "kyu8":
            return .kyu8
        case "4k", "kyu4":
            return .kyu4
        case "1d", "dan1":
            return .dan1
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
