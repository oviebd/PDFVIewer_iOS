import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appTheme: AppTheme
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        List {
            appearanceSection
            subscriptionSection
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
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
        Section {
            Picker(AppStrings.Settings.theme, selection: themeBinding) {
                ForEach(ThemePreference.allCases) { preference in
                    Text(preference.displayName).tag(preference)
                }
            }
            .pickerStyle(.segmented)
            .listRowInsets(EdgeInsets(
                top: AppSpacing.sm,
                leading: AppSpacing.md,
                bottom: AppSpacing.sm,
                trailing: AppSpacing.md
            ))

            Text(appTheme.themePreference.subtitle)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.textSecondary)
        } header: {
            Text(AppStrings.Settings.appearance)
        }
    }

    private var subscriptionSection: some View {
        Section {
            HStack {
                Text(AppStrings.Settings.currentPlan)
                Spacer()
                Text(viewModel.currentPlanName)
                    .foregroundColor(AppColors.textSecondary)
            }

            if let statusText = viewModel.statusText {
                HStack {
                    Text(AppStrings.Settings.status)
                    Spacer()
                    Text(statusText)
                        .foregroundColor(AppColors.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
            }

            Button {
                viewModel.isShowingPaywall = true
            } label: {
                Text(viewModel.planActionTitle)
            }

            Button {
                viewModel.restorePurchases()
            } label: {
                HStack {
                    Text(AppStrings.Settings.restorePurchases)
                    if viewModel.isRestoring {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .disabled(viewModel.isRestoring)

            if viewModel.isPremium {
                Link(destination: URL(string: "https://apps.apple.com/account/subscriptions")!) {
                    Text(AppStrings.Settings.manageSubscription)
                }
            }
        } header: {
            Text(AppStrings.Settings.subscription)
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

#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(AppTheme.shared)
    }
}
