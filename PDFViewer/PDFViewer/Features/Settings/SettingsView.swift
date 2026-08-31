import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appTheme: AppTheme
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.xl) {
                appearanceSection
                membershipSection
                backupSection
                accountSection
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xxxl)
        }
        .background(AppColors.background.ignoresSafeArea())
        .navigationTitle(AppStrings.Settings.title)
        .navigationBarTitleDisplayMode(.inline)
        .solidNavigationChrome()
        .fullScreenCover(isPresented: $viewModel.isShowingPaywall) {
            PlanPage()
        }
        .alert(viewModel.alertTitle ?? "", isPresented: alertBinding) {
            Button(AppStrings.Navigation.ok, role: .cancel) {
                viewModel.alertTitle = nil
                viewModel.alertMessage = nil
            }
        } message: {
            if let message = viewModel.alertMessage {
                Text(message)
            }
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SettingsSectionHeader(title: AppStrings.Settings.appearance)

            SettingsThemePicker(selection: themeBinding)

            Text(appTheme.themePreference.subtitle)
                .font(AppFonts.footnote)
                .foregroundColor(AppColors.textSecondary)
                .padding(.horizontal, AppSpacing.xxs)
        }
    }

    private var membershipSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SettingsSectionHeader(title: AppStrings.Settings.subscription)

            SettingsMembershipCard(
                isPremium: viewModel.isPremium,
                planName: viewModel.currentPlanName,
                statusText: viewModel.statusText,
                actionTitle: viewModel.planActionTitle,
                onAction: { viewModel.isShowingPaywall = true }
            )
        }
    }

    private var backupSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SettingsSectionHeader(title: AppStrings.Cloud.backupTitle)

            NavigationLink {
                CloudBrowseView()
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    ZStack {
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                            .fill(AppColors.iconBadgeBackground)
                            .frame(width: AppSpacing.colorIndicatorMedium, height: AppSpacing.colorIndicatorMedium)

                        Image(systemName: AppImages.cloud)
                            .font(AppFonts.iconSmall)
                            .foregroundColor(AppColors.primary)
                    }

                    Text(AppStrings.Cloud.backupTitle)
                        .font(AppFonts.body)
                        .foregroundColor(AppColors.textPrimary)

                    Spacer()

                    Image(systemName: AppImages.chevronRight)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(AppColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                    .stroke(AppColors.separator, lineWidth: AppSpacing.borderThin)
            )
        }
    }

    private var accountSection: some View {        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            SettingsSectionHeader(title: AppStrings.Settings.account)

            VStack(spacing: 0) {
                SettingsActionRow(
                    icon: AppImages.restore,
                    title: AppStrings.Settings.restorePurchases,
                    isLoading: viewModel.isRestoring,
                    showsDivider: viewModel.isPremium,
                    action: { viewModel.restorePurchases() }
                )

                if viewModel.isPremium {
                    SettingsActionRow(
                        icon: AppImages.creditCard,
                        title: AppStrings.Settings.manageSubscription,
                        action: { viewModel.openManageSubscription() }
                    )
                }
            }
            .background(AppColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                    .stroke(AppColors.separator, lineWidth: AppSpacing.borderThin)
            )
        }
    }

    private var themeBinding: Binding<ThemePreference> {
        Binding(
            get: { appTheme.themePreference },
            set: { appTheme.setThemePreference($0) }
        )
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { viewModel.alertMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.alertTitle = nil
                    viewModel.alertMessage = nil
                }
            }
        )
    }
}

private struct SettingsSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(AppFonts.captionBold)
            .foregroundColor(AppColors.textSecondary)
            .textCase(.uppercase)
            .padding(.horizontal, AppSpacing.xxs)
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(AppTheme.shared)
    }
}
