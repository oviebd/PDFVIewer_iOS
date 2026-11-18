import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appTheme: AppTheme
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: AppSpacing.sectionSpacing) {
                SettingsHeroHeader(
                    isPremium: viewModel.isPremium,
                    planName: viewModel.currentPlanName
                )

                membershipSection
                appearanceSection
                backupSection
                accountSection
            }
            .readableContentWidth()
            .padding(.horizontal, AppSpacing.md)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xxxl)
        }
        .appScreenBackground()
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
        AppSettingsSection(
            title: AppStrings.Settings.appearance,
            subtitle: AppStrings.Settings.themeSectionHint
        ) {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                SettingsThemePicker(selection: themeBinding)
                
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: appTheme.themePreference.iconName)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.primary)
                    
                    Text(appTheme.themePreference.subtitle)
                        .font(AppFonts.footnote)
                        .foregroundColor(AppColors.textSecondary)
                        .animation(AppAnimations.easeFast, value: appTheme.themePreference)
                }
                .padding(AppSpacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColors.brandSurface)
                .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous))
            }
        }
    }

    private var membershipSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            AppSectionHeader(title: AppStrings.Settings.subscription)
            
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
        AppSettingsSection(title: AppStrings.Cloud.backupTitle, edgeToEdge: true) {
            NavigationLink {
                CloudBrowseView()
            } label: {
                SettingsLinkRow(
                    icon: AppImages.cloud,
                    title: AppStrings.Cloud.backupTitle,
                    subtitle: AppStrings.Settings.backupSubtitle,
                    tint: AppColors.primary
                )
            }
            .buttonStyle(AppPressableStyle())
        }
    }

    private var accountSection: some View {
        AppSettingsSection(
            title: AppStrings.Settings.account,
            subtitle: AppStrings.Settings.accountSubtitle,
            edgeToEdge: true
        ) {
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

#Preview("Light") {
    NavigationStack {
        SettingsView()
            .environmentObject(AppTheme.shared)
    }
}

#Preview("Dark") {
    NavigationStack {
        SettingsView()
            .environmentObject(AppTheme.shared)
    }
    .preferredColorScheme(.dark)
}
