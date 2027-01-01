import SwiftUI

struct BoardView: View {
    let board: GoBoard
    let lastPoint: Point?
    let enabled: Bool
    let isViewingHistory: Bool
    let onTap: (Point) -> Void
    let onReturnToLatest: () -> Void

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            // Half-step margin keeps edge stones fully on the board and uses the rest of the square.
            let step = side / CGFloat(board.size)
            let inset = step / 2
            let grid = step * CGFloat(board.size - 1)

            ZStack {
                Color(.sRGB, red: 125 / 255, green: 59 / 255, blue: 41 / 255, opacity: 1)
                    .saturation(isViewingHistory ? 0.45 : 1.0)
                Canvas { context, _ in
                    var lines = Path()
                    for i in 0..<board.size {
                        let offset = inset + CGFloat(i) * step
                        lines.move(to: CGPoint(x: inset, y: offset))
                        lines.addLine(to: CGPoint(x: inset + grid, y: offset))
                        lines.move(to: CGPoint(x: offset, y: inset))
                        lines.addLine(to: CGPoint(x: offset, y: inset + grid))
                    }
                    context.stroke(lines, with: .color(Color(white: 0.82)), lineWidth: 1)

                    for star in starPoints(size: board.size) {
                        let center = CGPoint(
                            x: inset + CGFloat(star.x) * step,
                            y: inset + CGFloat(star.y) * step
                        )
                        let r: CGFloat = board.size == 9 ? 3.5 : 3
                        context.fill(
                            Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                            with: .color(Color(white: 0.82))
                        )
                    }

                    let stoneR = step * 0.40
                    for y in 0..<board.size {
                        for x in 0..<board.size {
                            let point = Point(x: x, y: y)
                            let stone = board.stone(at: point)
                            guard stone != .empty else { continue }
                            let center = CGPoint(
                                x: inset + CGFloat(x) * step,
                                y: inset + CGFloat(y) * step
                            )
                            let rect = CGRect(
                                x: center.x - stoneR,
                                y: center.y - stoneR,
                                width: stoneR * 2,
                                height: stoneR * 2
                            )
                            context.fill(Path(ellipseIn: rect), with: .color(stone == .black ? Color(white: 0.05) : .white))
                            context.stroke(
                                Path(ellipseIn: rect),
                                with: .color(stone == .black ? Color(white: 0.75) : Color(white: 0.15)),
                                lineWidth: 1
                            )

                            if lastPoint == point {
                                let mark: CGFloat = max(2, stoneR * 0.28)
                                let markRect = CGRect(
                                    x: center.x - mark,
                                    y: center.y - mark,
                                    width: mark * 2,
                                    height: mark * 2
                                )
                                context.fill(
                                    Path(ellipseIn: markRect),
                                    with: .color(stone == .black ? .white : .black)
                                )
                            }
                        }
                    }
                }

                ForEach(0..<board.size, id: \.self) { y in
                    ForEach(0..<board.size, id: \.self) { x in
                        let point = Point(x: x, y: y)
                        Button {
                            onTap(point)
                        } label: {
                            Color.clear
                                .frame(width: step, height: step)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!enabled)
                        .position(
                            x: inset + CGFloat(x) * step,
                            y: inset + CGFloat(y) * step
                        )
                        .accessibilityLabel("\(x),\(y)")
                        .accessibilityIdentifier("point-\(x)-\(y)")
                    }
                }

                if isViewingHistory {
                    Button {
                        onReturnToLatest()
                    } label: {
                        Color(white: 0.5)
                            .opacity(0.18)
                            .frame(width: side, height: side)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Return to current board")
                    .accessibilityIdentifier("history-return-to-latest")
                }
            }
            .frame(width: side, height: side)
            .clipped()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func starPoints(size: Int) -> [Point] {
        let coords = size == 9 ? [2, 4, 6] : [3, 9, 15]
        var points: [Point] = []
        for y in coords {
            for x in coords {
                points.append(Point(x: x, y: y))
            }
        }
        return points
    }
}
