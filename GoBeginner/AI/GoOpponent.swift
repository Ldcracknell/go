import Foundation

/// A local Go opponent. New levels are added by listing them in `OpponentLevel`.
protocol GoOpponent {
    var id: String { get }
    var displayName: String { get }

    func chooseMove(in game: GoGame) -> Move
}

enum OpponentLevel: String, CaseIterable, Identifiable {
    case beginner
    case easy
    case medium
    case strong

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .beginner: return "Beginner"
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }

    func makeOpponent() -> GoOpponent {
        switch self {
        case .beginner:
            return AmyBotBeginner()
        case .easy:
            return HeuristicOpponent(level: .easy)
        case .medium:
            return HeuristicOpponent(level: .medium)
        case .strong:
            return HeuristicOpponent(level: .strong)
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
