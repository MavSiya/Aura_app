import SwiftUI

struct WeeklyForecastView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: WeeklyForecastViewModel
    @State private var showsAllFactors = false
    @State private var showsFactorInfo = false

    init(viewModel: WeeklyForecastViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScreenScaffold {
                AppHeader(title: "Weekly Forecast", subtitle: viewModel.dateRange)
            } content: {
                // Status, outlook, selected day and the top factors fit on one screen;
                // personal triggers and the disclaimer follow below.
                VStack(spacing: 12) {
                    if let forecast = viewModel.forecast {
                        weeklyStatusCard(forecast)
                        outlookStrip
                        if let day = viewModel.selectedDay { dayDetailCard(day) }
                        riskFactorsCard
                        if !viewModel.customTriggers.isEmpty { customTriggersCard }
                        ResearchDisclaimer()
                    } else {
                        Text("No forecast yet. Pull to refresh once you're online.")
                            .font(.auraSubhead)
                            .foregroundStyle(Theme.Palette.inkMuted)
                            .frame(maxWidth: .infinity)
                            .auraCard()
                    }
                }
            } bottom: {
                EmptyView()
            }
            .refreshable { await viewModel.refresh() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.auraSubheadStrong)
                        .foregroundStyle(Theme.Palette.brand)
                }
            }
        }
    }

    // MARK: Cards

    private func bandPill(_ band: RiskBand) -> some View {
        Text(band.title)
            .font(Theme.Font.sans(.bold, 11))
            .foregroundStyle(band.textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(band.softColor)
            .clipShape(.capsule)
            .overlay(Capsule().stroke(band.textColor, lineWidth: 1))
    }

    private func weeklyStatusCard(_ forecast: ForecastDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                bandPill(viewModel.weekBand)
                Text(viewModel.statusSummary)
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForecastStatusBadge(forecast: forecast, isStale: viewModel.isStale)
        }
        .auraCard(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Overall weekly status, \(viewModel.weekBand.title). \(viewModel.statusSummary)")
    }

    private var outlookStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("7-Day Risk Outlook")
                .font(.auraSection)
                .foregroundStyle(Theme.Palette.ink)

            HStack(spacing: 5) {
                ForEach(viewModel.days) { day in
                    let isSelected = day.id == viewModel.selectedDay?.id
                    let date = LocalDay.date(from: day.date) ?? .now
                    Button { viewModel.select(day) } label: {
                        VStack(spacing: 5) {
                            Text(date.formatted(.dateTime.weekday(.abbreviated)))
                                .font(Theme.Font.sans(.semibold, 11))
                                .foregroundStyle(Theme.Palette.inkMuted)
                            Text(date.formatted(.dateTime.day()))
                                .font(.auraSection)
                                .foregroundStyle(Theme.Palette.ink)
                            Circle()
                                .fill(day.band.fillColor)
                                .frame(width: 7, height: 7)
                            Text("\(day.percent)%")
                                .font(Theme.Font.sans(.bold, 12))
                                .foregroundStyle(day.band.textColor)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(isSelected ? Theme.Palette.brandSoft : Theme.Palette.surface)
                        .clipShape(.rect(cornerRadius: Theme.Radius.chip))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.chip)
                                .stroke(isSelected ? Theme.Palette.brand : Theme.Palette.border, lineWidth: isSelected ? 1.5 : 1)
                        )
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide).month().day())), \(day.percent)%, \(day.band.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    private func dayDetailCard(_ day: ForecastDTO.Day) -> some View {
        let date = LocalDay.date(from: day.date) ?? .now
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                RiskGauge(score: day.percent, band: day.band, size: 76)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                            .font(.auraSection)
                            .foregroundStyle(Theme.Palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if viewModel.selectedIsPeak {
                            Text("Peak")
                                .font(Theme.Font.sans(.bold, 11))
                                .foregroundStyle(Theme.Palette.brand)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Theme.Palette.brandSoft)
                                .clipShape(.capsule)
                        }
                    }
                    Text(viewModel.forecastTriggerText)
                        .font(.auraCaption)
                        .foregroundStyle(Theme.Palette.inkMuted)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if viewModel.showsRecommendations {
                VStack(spacing: 6) {
                    ForEach(viewModel.recommendations.prefix(2), id: \.self) { item in
                        recommendationRow(item)
                    }
                }
            }
        }
        .auraCard(padding: 14)
    }

    private var riskFactorsCard: some View {
        let all = viewModel.explanations
        let shown = showsAllFactors ? all : Array(all.prefix(3))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Key Risk Factors")
                    .font(.auraSection)
                    .foregroundStyle(Theme.Palette.ink)
                Button {
                    showsFactorInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("What the arrows mean")
                .popover(isPresented: $showsFactorInfo) {
                    factorInfo
                        .presentationCompactAdaptation(.popover)
                }
                Spacer(minLength: 8)
                if all.count > 3 {
                    Button(showsAllFactors ? "Show less" : "Show all \(all.count)") {
                        withAnimation(.snappy) { showsAllFactors.toggle() }
                    }
                    .font(.auraFootnoteStrong)
                    .foregroundStyle(Theme.Palette.brand)
                }
            }
            if all.isEmpty {
                Text("No trigger stands out in your recent diary.")
                    .font(.auraCaption)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 8) {
                    ForEach(shown) { explanation in
                        factorRow(explanation)
                    }
                }
            }
        }
        .auraCard(padding: 14)
    }

    private var factorInfo: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Raises your estimated risk", systemImage: "arrow.up")
                .foregroundStyle(Theme.Palette.high)
            Label("Lowers your estimated risk", systemImage: "arrow.down")
                .foregroundStyle(Theme.Palette.low)
            HStack(spacing: 6) {
                StrengthMeter(level: 1, tint: Theme.Palette.inkMuted)
                Text("slightly")
                StrengthMeter(level: 3, tint: Theme.Palette.inkMuted)
                Text("strongly")
            }
            .foregroundStyle(Theme.Palette.inkMuted)
            Text("The bars show how strongly the factor moves the estimate. Factors with no effect aren't listed.")
                .foregroundStyle(Theme.Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            Text("Risk bands: \(viewModel.bands.summary).")
                .foregroundStyle(Theme.Palette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.auraCaption)
        .padding(14)
        .frame(width: 260, alignment: .leading)
    }

    private func factorRow(_ explanation: ForecastDTO.Explanation) -> some View {
        // Raising factors use the warm risk colours, lowering ones the green "low" style.
        let tint = explanation.tint
        let background = explanation.background
        return HStack(spacing: 10) {
            Image(systemName: viewModel.icon(for: explanation))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(background)
                .clipShape(.rect(cornerRadius: 7))

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(explanation.displayName)
                        .font(.auraSubheadBold)
                        .foregroundStyle(Theme.Palette.ink)
                        .lineLimit(1)
                    if StandardTrigger.isCustom(explanation.trigger) { CustomTriggerMark() }
                }
                Text(explanation.detail)
                    .font(.auraFootnote)
                    .foregroundStyle(Theme.Palette.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 5) {
                Image(systemName: explanation.direction == .raises ? "arrow.up" : "arrow.down")
                    .font(.system(size: 10, weight: .bold))
                StrengthMeter(level: explanation.strength.level, tint: tint)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(background)
            .clipShape(.rect(cornerRadius: 6))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(explanation.detail)
        }
    }

    private var customTriggersCard: some View {
        SectionCard(title: "Your Personal Triggers", subtitle: "The model learns these from your own diary") {
            VStack(spacing: 12) {
                ForEach(viewModel.customTriggers) { status in
                    HStack(spacing: 12) {
                        Image(systemName: status.status == .active ? "checkmark.seal" : "hourglass")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.Palette.brand)
                            .frame(width: 34, height: 34)
                            .background(Theme.Palette.brandSoft)
                            .clipShape(.rect(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(viewModel.customTriggerName(status))
                                    .font(.auraSubheadBold)
                                    .foregroundStyle(Theme.Palette.ink)
                                CustomTriggerMark()
                            }
                            Text(viewModel.customTriggerDetail(status))
                                .font(.auraCaption)
                                .foregroundStyle(Theme.Palette.inkMuted)
                        }
                        Spacer(minLength: 8)
                    }
                }
            }
        }
    }

    /// Plain advice text; not a checklist.
    private func recommendationRow(_ item: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lightbulb")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.Palette.brand)
                .padding(.top, 2)
            Text(item)
                .font(.auraCaption)
                .foregroundStyle(Theme.Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Three rising bars, `level` of them filled: how strongly a factor moves the estimate.
struct StrengthMeter: View {
    let level: Int
    let tint: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...3, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 1)
                    .fill(bar <= level ? tint : tint.opacity(0.25))
                    .frame(width: 3, height: CGFloat(4 + bar * 3))
            }
        }
        .accessibilityHidden(true)
    }
}
