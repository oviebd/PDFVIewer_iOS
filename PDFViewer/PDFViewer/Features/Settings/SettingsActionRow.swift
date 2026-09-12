import SwiftUI

struct SettingsActionRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var isLoading: Bool = false
    var showsDivider: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(spacing: AppSpacing.md) {
                    AppIconBadge(systemName: icon)
                    
                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(title)
                            .font(AppFonts.body.weight(.medium))
                            .foregroundColor(AppColors.textPrimary)
                        
                        if let subtitle {
                            Text(subtitle)
                                .font(AppFonts.caption)
                                .foregroundColor(AppColors.textSecondary)
                        }
                    }
                    
                    Spacer()
                    
                    if isLoading {
                        ProgressView()
                            .tint(AppColors.primary)
                    } else {
                        Image(systemName: AppImages.chevronRight)
                            .font(AppFonts.caption.weight(.semibold))
                            .foregroundColor(AppColors.textTertiary)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.md)
                .contentShape(Rectangle())

                if showsDivider {
                    Divider()
                        .padding(.leading, AppSpacing.md + AppSpacing.colorIndicatorMedium + AppSpacing.md)
                }
            }
        }
        .buttonStyle(AppPressableStyle())
        .disabled(isLoading)
    }
}

#Preview {
    VStack(spacing: 0) {
        SettingsActionRow(
            icon: AppImages.restore,
            title: AppStrings.Settings.restorePurchases,
            showsDivider: true,
            action: {}
        )
        SettingsActionRow(
            icon: AppImages.creditCard,
            title: AppStrings.Settings.manageSubscription,
            action: {}
        )
    }
    .appCardStyle()
    .padding()
    .background(AppColors.background)
}
