import Foundation

enum Stone: Int, Equatable, Hashable {
    case empty = 0
    case black = 1
    case white = 2

    var opponent: Stone {
        switch self {
        case .black: return .white
        case .white: return .black
        case .empty: return .empty
        }
    }

    var name: String {
        switch self {
        case .black: return "Black"
        case .white: return "White"
        case .empty: return "Empty"
        }
    }
}
