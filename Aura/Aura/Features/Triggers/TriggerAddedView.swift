import SwiftUI

// MARK: - Trigger added confirmation

struct TriggerAddedView: View {
    let trigger: CustomTrigger
    let onBackToTracking: () -> Void
    let onAddAnother: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 24) {
                    successMark
                    textStack
                    previewCard
                }
                .padding(.horizontal, Theme.Spacing.screen)
                .padding(.top, 60)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 12) {
                PrimaryButton(title: "Back to Tracking", action: onBackToTracking)
                SecondaryButton(title: "Add Another Trigger", action: onAddAnother)
            }
            .padding(.horizontal, Theme.Spacing.screen)
            .padding(.vertical, 12)
        }
        .background(Theme.Palette.canvas)
    }

    private var successMark: some View {
        Circle()
            .fill(Theme.Palette.brandSoft)
            .frame(width: 112, height: 112)
            .overlay {
                Circle()
                    .fill(Theme.Palette.brand)
                    .frame(width: 72, height: 72)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(.white)
                    }
            }
    }

    private var textStack: some View {
        VStack(spacing: 12) {
            Text("Trigger Added!")
                .font(.auraTitleXL)
                .foregroundStyle(Theme.Palette.ink)

            Text("\u{201C}\(trigger.name)\u{201D} has been successfully created and linked to your daily \(trigger.category.rawValue.lowercased()) tracker.")
                .font(.auraBody)
                .foregroundStyle(Theme.Palette.inkMuted)
                .multilineTextAlignment(.center)
        }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("TRIGGER PREVIEW")
                    .font(Theme.Font.outfit(.bold, 14))
                    .foregroundStyle(Theme.Palette.inkFaint)
                Spacer()
                StatusPill(
                    text: trigger.category.rawValue,
                    tint: Theme.Palette.brand,
                    background: Theme.Palette.brandSoft
                )
            }

            HStack(spacing: 16) {
                Image(systemName: trigger.iconName)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Theme.Palette.brand)
                    .frame(width: 56, height: 56)
                    .background(Theme.Palette.brandSoft)
                    .clipShape(.circle)

                VStack(alignment: .leading, spacing: 4) {
                    Text(trigger.name)
                        .font(Theme.Font.outfit(.bold, 20))
                        .foregroundStyle(Theme.Palette.ink)
                    Text("Assigned to \(trigger.category.rawValue) trigger list")
                        .font(.auraSubhead)
                        .foregroundStyle(Theme.Palette.inkMuted)
                }
                Spacer(minLength: 0)
            }

            if trigger.showsInQuickTriggers {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 14, weight: .medium))
                    Text("Added to Quick Triggers on Daily Check-in Form")
                        .font(.auraCaption)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.Palette.low)
            }
        }
        .auraCard()
    }
}
