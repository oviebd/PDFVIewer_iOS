import SwiftUI
import Combine
import UIKit

@MainActor
final class SettingsViewModel: ObservableObject {
    private let subscriptionManager = SubscriptionManager.shared
    private var cancellables = Set<AnyCancellable>()

    @Published var isPremium: Bool = false
    @Published var currentPlanName: String = AppStrings.Settings.freePlan
    @Published var expirationDate: Date?
    @Published var willRenew: Bool = false
    @Published var isRestoring = false
    @Published var isShowingPaywall = false
    @Published var alertTitle: String?
    @Published var alertMessage: String?

    init() {
        syncFromManager()

        subscriptionManager.$isPremium
            .receive(on: DispatchQueue.main)
            .assign(to: &$isPremium)

        subscriptionManager.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.syncFromManager()
            }
            .store(in: &cancellables)
    }

    var planActionTitle: String {
        isPremium ? AppStrings.Settings.changePlan : AppStrings.Settings.upgradePlan
    }

    var statusText: String? {
        guard isPremium else { return nil }

        if currentPlanName.contains("Lifetime") {
            return AppStrings.Settings.lifetimeAccess
        }

        guard let expirationDate else { return nil }

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        let prefix = willRenew ? AppStrings.Settings.renewsOn : AppStrings.Settings.expiresOn
        return "\(prefix) \(formatter.string(from: expirationDate))"
    }

    func openManageSubscription() {
        guard let url = URL(string: "https://apps.apple.com/account/subscriptions") else { return }
        UIApplication.shared.open(url)
    }

    func restorePurchases() {
        guard !isRestoring else { return }

        isRestoring = true
        Task {
            do {
                let info = try await PurchaseManager.shared.restorePurchases()
                let hasPremium = info.entitlements[RevenueCatConfig.entitlementId]?.isActive == true
                alertTitle = AppStrings.Settings.restorePurchases
                alertMessage = hasPremium ? AppStrings.Settings.restoreSuccess : AppStrings.Settings.restoreNothingFound
            } catch {
                alertTitle = AppStrings.Settings.restorePurchases
                alertMessage = AppStrings.Settings.restoreError
            }
            isRestoring = false
        }
    }

    private func syncFromManager() {
        isPremium = subscriptionManager.isPremium
        currentPlanName = subscriptionManager.planDisplayName
        expirationDate = subscriptionManager.subscriptionExpirationDate
        willRenew = subscriptionManager.subscriptionInfo?.willRenew ?? false
    }
}
