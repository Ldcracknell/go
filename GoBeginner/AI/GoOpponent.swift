import Foundation

/// A local Go opponent. Add more levels later by conforming another type
/// and listing it in `OpponentLevel`.
protocol GoOpponent {
    var id: String { get }
    var displayName: String { get }
    var rankLabel: String { get }

    func chooseMove(in game: GoGame) -> Move
}

enum OpponentLevel: String, CaseIterable, Identifiable {
    case amyBotBeginner

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .amyBotBeginner:
            return "amybot-beginner"
        }
    }

    var rankLabel: String {
        switch self {
        case .amyBotBeginner:
            return "25k"
        }
    }

    func makeOpponent() -> GoOpponent {
        switch self {
        case .amyBotBeginner:
            return AmyBotBeginner()
        }
    }
}
