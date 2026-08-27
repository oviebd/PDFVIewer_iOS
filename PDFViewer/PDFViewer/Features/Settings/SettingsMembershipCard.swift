import SwiftUI

struct SettingsMembershipCard: View {
    let isPremium: Bool
    let planName: String
    let statusText: String?
    let actionTitle: String
    let onAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            header
            if !isPremium {
                Text(AppStrings.Settings.premiumUnlockSubtitle)
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.textSecondary)
            }
            actionButton
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous))
        .overlay {
            if !isPremium {
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                    .stroke(AppColors.separator, lineWidth: AppSpacing.borderThin)
            }
        }
        .shadow(
            color: isPremium ? AppColors.primary.opacity(0.28) : AppColors.shadowLight,
            radius: isPremium ? AppSpacing.shadowRadiusMedium : AppSpacing.shadowRadiusLight,
            x: 0,
            y: AppSpacing.xxs
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            iconBadge

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(planName)
                    .font(AppFonts.headline)
                    .foregroundColor(isPremium ? AppColors.onPrimary : AppColors.textPrimary)

                if let statusText {
                    Text(statusText)
                        .font(AppFonts.caption)
                        .foregroundColor(isPremium ? AppColors.onPrimary.opacity(0.85) : AppColors.textSecondary)
                }
            }

            Spacer(minLength: AppSpacing.xs)

            if isPremium {
                Text(AppStrings.Settings.active)
                    .font(AppFonts.captionBold)
                    .foregroundColor(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.xs)
                    .padding(.vertical, AppSpacing.xxs)
                    .background(
                        Capsule()
                            .fill(AppColors.onPrimary.opacity(0.2))
                    )
            }
        }
    }

    private var iconBadge: some View {
        ZStack {
            Circle()
                .fill(isPremium ? AppColors.onPrimary.opacity(0.18) : AppColors.iconBadgeBackground)
                .frame(width: AppSpacing.colorIndicatorContainer, height: AppSpacing.colorIndicatorContainer)

            Image(systemName: isPremium ? AppImages.crown : AppImages.ai)
                .font(AppFonts.iconMedium)
                .foregroundColor(isPremium ? AppColors.onPrimary : AppColors.primary)
        }
    }

    private var actionButton: some View {
        Button(action: onAction) {
            Text(actionTitle)
                .font(AppFonts.headline)
                .foregroundColor(isPremium ? AppColors.primary : AppColors.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: AppSpacing.buttonHeight)
                .background(buttonBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var cardBackground: some View {
        if isPremium {
            LinearGradient(
                colors: AppColors.premiumGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            AppColors.cardBackground
        }
    }

    @ViewBuilder
    private var buttonBackground: some View {
        if isPremium {
            AppColors.onPrimary
        } else {
            LinearGradient(
                colors: AppColors.premiumGradient,
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}

#Preview {
    VStack(spacing: AppSpacing.lg) {
        SettingsMembershipCard(
            isPremium: false,
            planName: AppStrings.Settings.freePlan,
            statusText: nil,
            actionTitle: AppStrings.Settings.upgradePlan,
            onAction: {}
        )
        SettingsMembershipCard(
            isPremium: true,
            planName: "Yearly Subscription",
            statusText: "Renews on Aug 23, 2027",
            actionTitle: AppStrings.Settings.changePlan,
            onAction: {}
        )
    }
    .padding()
    .background(AppColors.background)
}
