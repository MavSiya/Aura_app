import SwiftUI

/// Wrapping layout for chip rows — the design wraps trigger chips across lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rows: [[LayoutSubviews.Element]] = [[]]
        var rowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].isEmpty ? size.width : rowWidth + spacing + size.width
            if needed > maxWidth && !rows[rows.count - 1].isEmpty {
                rows.append([subview])
                rowWidth = size.width
            } else {
                rows[rows.count - 1].append(subview)
                rowWidth = needed
            }
        }

        let rowHeights = rows.map { row in
            row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        }
        let totalHeight = rowHeights.reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? rowWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Filled line chart, used for the 30-day risk history.
struct TrendChart: View {
    /// Oldest first.
    let values: [Double]
    /// Top of the y axis. The chart grows past it if a value is higher.
    var maxValue: Double = 100

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            if values.count < 2 {
                Text("Not enough data yet")
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkFaint)
                    .frame(width: width, height: height)
            } else {
                let top = max(values.max() ?? maxValue, maxValue)
                let points = values.enumerated().map { index, value in
                    CGPoint(
                        x: width * Double(index) / Double(values.count - 1),
                        y: height - (height * value / top)
                    )
                }

                ZStack {
                    // Gradient fill beneath the line.
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: height))
                        path.addLines(points)
                        path.addLine(to: CGPoint(x: width, y: height))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [Theme.Palette.brand.opacity(0.25), Theme.Palette.brand.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in path.addLines(points) }
                        .stroke(
                            Theme.Palette.brand,
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                        )

                    if let last = points.last {
                        Circle()
                            .fill(Theme.Palette.brand)
                            .frame(width: 9, height: 9)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .position(last)
                    }
                }
            }
        }
    }
}
