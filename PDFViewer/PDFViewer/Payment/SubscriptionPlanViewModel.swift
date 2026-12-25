import SwiftUI
import Combine

class SubscriptionPlanViewModel: ObservableObject {
    
    // Use the singleton of the subscriptionManager
    private let subscriptionManager = SubscriptionManager.shared
    private var cancellables = Set<AnyCancellable>()
    
    @Published var isPremium: Bool = false
    @Published var currentPlanName: String = "Free"
    @Published var expirationDate: Date? = nil
    
    // MARK: - Alert States
    @Published var isShowingPremiumAlert: Bool = false
    @Published var isShowingPaywall: Bool = false
    @Published private(set) var premiumAlertTitle = ""
    @Published private(set) var premiumAlertMessage = ""
    
    init() {
        // Observe changes from SubscriptionManager singleton
        isPremium = subscriptionManager.isPremium
        currentPlanName = subscriptionManager.planDisplayName
        expirationDate = subscriptionManager.subscriptionExpirationDate
        
        subscriptionManager.$isPremium
            .receive(on: DispatchQueue.main)
            .assign(to: &$isPremium)
        
        // Sync plan display name
        subscriptionManager.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.currentPlanName = self.subscriptionManager.planDisplayName
                self.expirationDate = self.subscriptionManager.subscriptionExpirationDate
            }
            .store(in: &cancellables)
    }
    
    var freePDFs: Int { SubscriptionManager.freePDFs }
    var freeFolders: Int { SubscriptionManager.freeFolders }

    // MARK: - What needs Premium

    enum Limit {
        case pdfs, folders, export, backup
        /// Some of the picked PDFs did not fit.
        case pdfsLeftOut(Int)
    }

    /// Says what needs Premium, with a way to get it.
    func explain(_ limit: Limit) {
        switch limit {
        case .pdfs:
            premiumAlertTitle = AppStrings.Premium.pdfLimitTitle(freePDFs)
            premiumAlertMessage = AppStrings.Premium.pdfLimitMessage
        case .pdfsLeftOut(let count):
            premiumAlertTitle = AppStrings.Premium.pdfsLeftOutTitle(freePDFs)
            premiumAlertMessage = AppStrings.Premium.pdfsLeftOutMessage(count)
        case .folders:
            premiumAlertTitle = AppStrings.Premium.folderLimitTitle
            premiumAlertMessage = AppStrings.Premium.folderLimitMessage
        case .export:
            premiumAlertTitle = AppStrings.Premium.exportTitleAlert
            premiumAlertMessage = AppStrings.Premium.exportMessage
        case .backup:
            premiumAlertTitle = AppStrings.Premium.backupTitleAlert
            premiumAlertMessage = AppStrings.Premium.backupMessage
        }
        isShowingPremiumAlert = true
    }

    // MARK: - Logic Helpers

    func canImportMorePDFs(currentCount: Int) -> Bool {
        return isPremium || subscriptionManager.canImportPDF(currentCount: currentCount)
    }

    func remainingPDFs(currentCount: Int) -> Int {
        return isPremium ? .max : subscriptionManager.remainingPDFs(currentCount: currentCount)
    }

    func canCreateMoreFolders(currentCount: Int) -> Bool {
        return isPremium || subscriptionManager.canCreateFolder(currentCount: currentCount)
    }
}
