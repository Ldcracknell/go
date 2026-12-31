import Foundation

struct ScoreResult: Equatable {
    var blackArea: Int
    var whiteArea: Int
    var komi: Double
    var blackTotal: Double
    var whiteTotal: Double

    var summary: String {
        let blackText = format(blackTotal)
        let whiteText = format(whiteTotal)
        if blackTotal > whiteTotal {
            return "Black \(blackText), White \(whiteText). Black wins by \(format(blackTotal - whiteTotal))."
        }
        if whiteTotal > blackTotal {
            return "White \(whiteText), Black \(blackText). White wins by \(format(whiteTotal - blackTotal))."
        }
        return "Black \(blackText), White \(whiteText). Draw."
    }

    private func format(_ value: Double) -> String {
        if value == floor(value) {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }
}

enum Scoring {
    /// Chinese area scoring: stones on the board plus empty points surrounded by one color.
    /// Dead stones still on the board count as alive, so capture them before both players pass.
    static func areaScore(board: GoBoard, komi: Double) -> ScoreResult {
        var black = board.count(.black)
        var white = board.count(.white)
        var visited = Set<Point>()

        for y in 0..<board.size {
            for x in 0..<board.size {
                let start = Point(x: x, y: y)
                if board.stone(at: start) != .empty || visited.contains(start) {
                    continue
                }

                var region: [Point] = []
                var borders: Set<Stone> = []
                var stack = [start]
                visited.insert(start)

                while let current = stack.popLast() {
                    region.append(current)
                    for next in board.neighbors(of: current) {
                        let value = board.stone(at: next)
                        if value == .empty {
                            if !visited.contains(next) {
                                visited.insert(next)
                                stack.append(next)
                            }
                        } else {
                            borders.insert(value)
                        }
                    }
                }

                if borders == [.black] {
                    black += region.count
                } else if borders == [.white] {
                    white += region.count
                }
            }
        }

        return ScoreResult(
            blackArea: black,
            whiteArea: white,
            komi: komi,
            blackTotal: Double(black),
            whiteTotal: Double(white) + komi
        )
    }
}
