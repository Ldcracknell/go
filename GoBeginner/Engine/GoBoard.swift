import Foundation

struct Group {
    var stones: [Point]
    var liberties: Set<Point>
    var color: Stone
}

struct GoBoard: Equatable {
    let size: Int
    private(set) var cells: [Stone]

    init(size: Int) {
        self.size = size
        self.cells = Array(repeating: .empty, count: size * size)
    }

    func inBounds(_ point: Point) -> Bool {
        point.x >= 0 && point.y >= 0 && point.x < size && point.y < size
    }

    func index(_ point: Point) -> Int {
        point.y * size + point.x
    }

    func stone(at point: Point) -> Stone {
        cells[index(point)]
    }

    mutating func setStone(_ stone: Stone, at point: Point) {
        cells[index(point)] = stone
    }

    func neighbors(of point: Point) -> [Point] {
        let candidates = [
            Point(x: point.x - 1, y: point.y),
            Point(x: point.x + 1, y: point.y),
            Point(x: point.x, y: point.y - 1),
            Point(x: point.x, y: point.y + 1)
        ]
        return candidates.filter(inBounds)
    }

    func group(at point: Point) -> Group? {
        let color = stone(at: point)
        guard color != .empty else { return nil }

        var stones: [Point] = []
        var liberties: Set<Point> = []
        var seen: Set<Point> = [point]
        var stack: [Point] = [point]

        while let current = stack.popLast() {
            stones.append(current)
            for next in neighbors(of: current) {
                let value = stone(at: next)
                if value == .empty {
                    liberties.insert(next)
                } else if value == color && !seen.contains(next) {
                    seen.insert(next)
                    stack.append(next)
                }
            }
        }

        return Group(stones: stones, liberties: liberties, color: color)
    }

    func allGroups() -> [Group] {
        var visited: Set<Point> = []
        var groups: [Group] = []
        for y in 0..<size {
            for x in 0..<size {
                let point = Point(x: x, y: y)
                if stone(at: point) == .empty || visited.contains(point) {
                    continue
                }
                if let group = group(at: point) {
                    groups.append(group)
                    visited.formUnion(group.stones)
                }
            }
        }
        return groups
    }

    func hashValueForSuperko() -> Int {
        var hasher = Hasher()
        hasher.combine(size)
        for cell in cells {
            hasher.combine(cell)
        }
        return hasher.finalize()
    }

    func count(_ color: Stone) -> Int {
        cells.filter { $0 == color }.count
    }
}
