import SwiftUI

struct SettingsActionRow: View {
    let icon: String
    let title: String
    var isLoading: Bool = false
    var showsDivider: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(spacing: AppSpacing.sm) {
                    iconBadge

                    Text(title)
                        .font(AppFonts.body)
                        .foregroundColor(AppColors.textPrimary)

                    Spacer()

                    if isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: AppImages.chevronRight)
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
                .contentShape(Rectangle())

                if showsDivider {
                    Divider()
                        .padding(.leading, AppSpacing.md + AppSpacing.colorIndicatorMedium + AppSpacing.sm)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
    }

    private var iconBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                .fill(AppColors.iconBadgeBackground)
                .frame(width: AppSpacing.colorIndicatorMedium, height: AppSpacing.colorIndicatorMedium)

            Image(systemName: icon)
                .font(AppFonts.iconSmall)
                .foregroundColor(AppColors.primary)
        }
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
    .background(AppColors.cardBackground)
    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous))
    .padding()
    .background(AppColors.background)
}
