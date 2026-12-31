import Foundation

enum Move: Equatable {
    case play(Point)
    case pass
    case resign
}
