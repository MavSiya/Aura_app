import Charts
import SwiftUI

/// Estimated risk per day (the forecast made the day before) with the
/// logged outcome on top: migraine days are red, and a High forecast
/// (≥ 25 %, or the user's personal High boundary) is compared with what happened.
struct RiskHistoryChart: View {
    struct Point: Identifiable {
        let date: Date
        let percent: Double
        let outcome: Outcome?
        /// Where High started that day (percent).
        var highThreshold: Double = 25
        var id: Date { date }
    }

    /// A High forecast vs. the logged day. Only days with a known outcome get one.
    enum Outcome: CaseIterable {
        /// High forecast, migraine logged.
        case hit
        /// Not High, but a migraine was logged.
        case miss
        /// High forecast, no migraine.
        case falseAlarm

        var title: String {
            switch self {
            case .hit: "Migraine, forecast High"
            case .miss: "Migraine, forecast not High"
            case .falseAlarm: "High, no migraine"
            }
        }

        var color: Color {
            switch self {
            case .hit, .miss: Theme.Palette.high
            case .falseAlarm: Theme.Palette.moderate
            }
        }

        var symbol: BasicChartSymbolShape {
            switch self {
            case .hit: .circle
            case .miss: .triangle
            case .falseAlarm: .square
            }
        }
    }

    let points: [Point]
    /// Label the line "High for you".
    var isPersonal = false

    private var thresholdLabel: String {
        let current = Int((points.last?.highThreshold ?? 25).rounded())
        return isPersonal ? "High for you ≥ \(current)%" : "High ≥ \(current)%"
    }

    private var thresholdChanges: Bool {
        Set(points.map(\.highThreshold)).count > 1
    }

    var body: some View {
        let top = max(50, (points.map { max($0.percent, $0.highThreshold) }.max() ?? 0) + 5)
        Chart {
            ForEach(points) { point in
                AreaMark(x: .value("Date", point.date, unit: .day), y: .value("Risk", point.percent))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Theme.Palette.brand.opacity(0.22), Theme.Palette.brand.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Date", point.date, unit: .day), y: .value("Risk", point.percent), series: .value("Series", "Risk"))
                    .foregroundStyle(Theme.Palette.brand)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.monotone)
            }
            if thresholdChanges {
                // Personal boundary as it was on each day (it moves with the diary).
                ForEach(points) { point in
                    LineMark(x: .value("Date", point.date, unit: .day), y: .value("High", point.highThreshold), series: .value("Series", "High"))
                        .foregroundStyle(Theme.Palette.high.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .interpolationMethod(.stepEnd)
                        .annotation(position: .top, alignment: .trailing) {
                            if point.id == points.last?.id { thresholdText }
                        }
                }
            } else if let threshold = points.first?.highThreshold {
                RuleMark(y: .value("High", threshold))
                    .foregroundStyle(Theme.Palette.high.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading) { thresholdText }
            }
            ForEach(points.filter { $0.outcome != nil }) { point in
                if let outcome = point.outcome {
                    PointMark(x: .value("Date", point.date, unit: .day), y: .value("Risk", point.percent))
                        .symbol(outcome.symbol)
                        .symbolSize(36)
                        .foregroundStyle(outcome.color)
                }
            }
        }
        .chartYScale(domain: 0...top)
        .chartYAxis {
            AxisMarks(position: .leading, values: .stride(by: 25)) { value in
                AxisGridLine().foregroundStyle(Theme.Palette.border)
                AxisValueLabel {
                    if let percent = value.as(Double.self) {
                        Text("\(Int(percent))%").font(Theme.Font.sans(.medium, 9))
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                AxisGridLine().foregroundStyle(Theme.Palette.border.opacity(0.6))
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    .font(Theme.Font.sans(.medium, 9))
            }
        }
        .accessibilityLabel("Estimated risk chart, \(thresholdLabel)")
    }

    private var thresholdText: some View {
        Text(thresholdLabel)
            .font(Theme.Font.sans(.semibold, 9))
            .foregroundStyle(Theme.Palette.high)
    }
}

/// Key for the outcome markers.
struct RiskHistoryLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(RiskHistoryChart.Outcome.allCases, id: \.self) { outcome in
                HStack(spacing: 6) {
                    Image(systemName: icon(outcome))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(outcome.color)
                        .frame(width: 12)
                    Text(outcome.title)
                        .font(.auraFootnote)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
            }
        }
    }

    private func icon(_ outcome: RiskHistoryChart.Outcome) -> String {
        switch outcome {
        case .hit: "circle.fill"
        case .miss: "triangle.fill"
        case .falseAlarm: "square.fill"
        }
    }
}
