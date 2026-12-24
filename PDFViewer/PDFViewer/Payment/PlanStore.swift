//
//  PlanStore.swift
//  PDFViewer
//
//  The three ways to buy Premium, with prices from the App Store.
//

import Foundation
import RevenueCat

struct PlanOption: Identifiable, Equatable {
    enum Kind: CaseIterable {
        case yearly, monthly, lifetime
    }

    let kind: Kind
    /// As the App Store writes it, in the buyer's currency.
    let price: String

    var id: Kind { kind }

    var title: String {
        switch kind {
        case .yearly: return AppStrings.Premium.yearly
        case .monthly: return AppStrings.Premium.monthly
        case .lifetime: return AppStrings.Premium.lifetime
        }
    }

    var priceText: String {
        switch kind {
        case .yearly: return AppStrings.Premium.perYear(price)
        case .monthly: return AppStrings.Premium.perMonth(price)
        case .lifetime: return price
        }
    }
}

enum PurchaseOutcome {
    case purchased
    case cancelled
    /// For example, waiting for a parent to approve it.
    case pending
}

@MainActor
protocol PlanStore {
    func options() async throws -> [PlanOption]
    func buy(_ kind: PlanOption.Kind) async throws -> PurchaseOutcome
    /// True when an earlier purchase was found.
    func restore() async throws -> Bool
}

@MainActor
final class RevenueCatPlanStore: PlanStore {
    private var packages: [PlanOption.Kind: Package] = [:]

    nonisolated init() {}

    func options() async throws -> [PlanOption] {
        let available = try await Purchases.shared.offerings().current?.availablePackages ?? []
        packages = Dictionary(available.compactMap { package in Self.kind(of: package).map { ($0, package) } }, uniquingKeysWith: { first, _ in first })
        return PlanOption.Kind.allCases.compactMap { kind in
            packages[kind].map { PlanOption(kind: kind, price: $0.storeProduct.localizedPriceString) }
        }
    }

    func buy(_ kind: PlanOption.Kind) async throws -> PurchaseOutcome {
        guard let package = packages[kind] else { throw ErrorCode.productNotAvailableForPurchaseError }
        do {
            let result = try await Purchases.shared.purchase(package: package)
            if result.userCancelled { return .cancelled }
            return Self.hasPremium(result.customerInfo) ? .purchased : .pending
        } catch ErrorCode.purchaseCancelledError {
            return .cancelled
        } catch ErrorCode.paymentPendingError {
            return .pending
        }
    }

    func restore() async throws -> Bool {
        Self.hasPremium(try await Purchases.shared.restorePurchases())
    }

    private static func hasPremium(_ info: CustomerInfo) -> Bool {
        info.entitlements[RevenueCatConfig.entitlementId]?.isActive == true
    }

    private static func kind(of package: Package) -> PlanOption.Kind? {
        switch package.storeProduct.productIdentifier {
        case RevenueCatConfig.Products.yearly: return .yearly
        case RevenueCatConfig.Products.monthly: return .monthly
        case RevenueCatConfig.Products.lifetime: return .lifetime
        default: return nil
        }
    }
}
