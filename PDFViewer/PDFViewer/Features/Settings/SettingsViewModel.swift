import SwiftUI
import Combine

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published private(set) var isPremium = false
    @Published private(set) var planDetail = ""
    @Published private(set) var canManageSubscription = false
    @Published private(set) var isRestoring = false
    @Published var restoreMessage: String?

    private let subscriptions = SubscriptionManager.shared
    private let store: PlanStore
    private var cancellables = Set<AnyCancellable>()

    init(store: PlanStore = RevenueCatPlanStore()) {
        self.store = store
        update()
        subscriptions.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.update() }
            .store(in: &cancellables)
    }

    func manageSubscription() {
        guard let url = URL(string: "https://apps.apple.com/account/subscriptions") else { return }
        UIApplication.shared.open(url)
    }

    func restorePurchases() {
        guard !isRestoring else { return }
        isRestoring = true
        Task {
            do {
                restoreMessage = try await store.restore() ? AppStrings.Settings.restoreSuccess : AppStrings.Settings.restoreNothingFound
            } catch {
                restoreMessage = AppStrings.Settings.restoreError
            }
            isRestoring = false
        }
    }

    private func update() {
        isPremium = subscriptions.isPremium
        canManageSubscription = isPremium && subscriptions.subscriptionExpirationDate != nil
        planDetail = Self.detail(isPremium: isPremium, expires: subscriptions.subscriptionExpirationDate, renews: subscriptions.willRenew)
    }

    /// Premium with no end date was bought once.
    static func detail(isPremium: Bool, expires: Date?, renews: Bool) -> String {
        guard isPremium else { return AppStrings.Settings.freeDetail }
        guard let expires else { return "\(AppStrings.Settings.premiumDetail) \(AppStrings.Settings.lifetime)" }
        let date = expires.formatted(date: .long, time: .omitted)
        return "\(AppStrings.Settings.premiumDetail) \(renews ? AppStrings.Settings.renews(date) : AppStrings.Settings.ends(date))"
    }
}
