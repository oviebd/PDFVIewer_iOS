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
                featureList
            }
            
            actionButton
        }
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                .stroke(
                    isPremium ? AppColors.onPrimary.opacity(0.25) : AppColors.separator.opacity(0.35),
                    lineWidth: AppSpacing.borderThin
                )
        }
        .shadow(
            color: isPremium ? AppColors.primary.opacity(0.3) : AppColors.shadowLight,
            radius: isPremium ? AppSpacing.shadowRadiusMedium : AppSpacing.shadowRadiusLight,
            x: 0,
            y: AppSpacing.xs
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            ZStack {
                Circle()
                    .fill(isPremium ? AppColors.onPrimary.opacity(0.2) : AppColors.brandSurface)
                    .frame(width: AppSpacing.colorIndicatorContainer + AppSpacing.xs,
                           height: AppSpacing.colorIndicatorContainer + AppSpacing.xs)
                
                Image(systemName: isPremium ? AppImages.crown : AppImages.ai)
                    .font(AppFonts.iconMedium)
                    .foregroundColor(isPremium ? AppColors.onPrimary : AppColors.primary)
            }
            
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(isPremium ? planName : AppStrings.Settings.currentPlan)
                    .font(AppFonts.caption.weight(.semibold))
                    .foregroundColor(isPremium ? AppColors.onPrimary.opacity(0.8) : AppColors.textSecondary)
                    .textCase(.uppercase)
                
                Text(isPremium ? AppStrings.Settings.active : AppStrings.Settings.freePlan)
                    .font(AppFonts.title2.weight(.bold))
                    .foregroundColor(isPremium ? AppColors.onPrimary : AppColors.textPrimary)
                
                if let statusText {
                    Text(statusText)
                        .font(AppFonts.caption)
                        .foregroundColor(isPremium ? AppColors.onPrimary.opacity(0.85) : AppColors.textSecondary)
                } else if !isPremium {
                    Text(AppStrings.Settings.premiumUnlockSubtitle)
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            
            Spacer(minLength: 0)
        }
    }
    
    private var featureList: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ForEach(AppStrings.Settings.premiumFeatures, id: \.self) { feature in
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.primary)
                    
                    Text(feature)
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.textPrimary)
                }
            }
        }
        .padding(AppSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.brandSurface)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
    }

    private var actionButton: some View {
        Button(action: {
            AppHaptics.light()
            onAction()
        }) {
            HStack(spacing: AppSpacing.xs) {
                if !isPremium {
                    Image(systemName: AppImages.crown)
                        .font(AppFonts.iconSmall)
                }
                Text(actionTitle)
                    .font(AppFonts.headline)
            }
            .foregroundColor(isPremium ? AppColors.primary : AppColors.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: AppSpacing.buttonHeight)
            .background(buttonBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
        }
        .buttonStyle(AppPressableStyle())
        .animation(AppAnimations.easeFast, value: isPremium)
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
            AppColors.elevatedSurface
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
    ScrollView {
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
    }
    .background(AppColors.background)
}
