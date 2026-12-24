//
//  AIAvailabilityService.swift
//  PDFViewer
//

import Foundation

protocol AIAvailabilityServiceProtocol {
    func currentStatus() -> AIAvailabilityStatus
}

struct AIAvailabilityService: AIAvailabilityServiceProtocol {
    func currentStatus() -> AIAvailabilityStatus {
        if #available(iOS 26.0, *) {
            return FoundationModelsAvailabilityChecker.currentStatus
        }
        return .unsupported
    }

    static func userMessage(for status: AIAvailabilityStatus) -> String {
        switch status {
        case .available:
            return ""
        case .unsupported:
            return AppStrings.AI.unsupported
        case .unavailable(.deviceNotEligible):
            return AppStrings.AI.deviceNotEligible
        case .unavailable(.modelNotReady):
            return AppStrings.AI.modelNotReady
        case .unavailable(.simulatorNotConfigured):
            return AppStrings.AI.simulatorUnavailable
        case .unavailable(.assetsMissing):
            return AppStrings.AI.assetsUnavailable
        case .unavailable(.unknown):
            return AppStrings.AI.unavailable
        }
    }
}

enum AIAvailabilityUnavailableReason: Equatable {
    case deviceNotEligible
    case modelNotReady
    case simulatorNotConfigured
    case assetsMissing
    case unknown
}

enum AIAvailabilityStatus: Equatable {
    case available
    case unsupported
    case unavailable(AIAvailabilityUnavailableReason)

    var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    /// False when this device can never answer. Then Ask is left out, and Settings says why.
    var canOfferAsk: Bool {
        self != .unsupported && self != .unavailable(.deviceNotEligible)
    }
}

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
enum FoundationModelsAvailabilityChecker {
    static var currentStatus: AIAvailabilityStatus {
        let model = SystemLanguageModel.default
        if model.isAvailable {
            return .available
        }

        switch model.availability {
        case .available:
            return .available
        case .unavailable(.deviceNotEligible):
            return .unavailable(.deviceNotEligible)
        case .unavailable(.modelNotReady):
            return .unavailable(.modelNotReady)
        case .unavailable:
            #if targetEnvironment(simulator)
            return .unavailable(.simulatorNotConfigured)
            #else
            return .unavailable(.unknown)
            #endif
        @unknown default:
            return .unavailable(.unknown)
        }
    }
}
#else
enum FoundationModelsAvailabilityChecker {
    static var currentStatus: AIAvailabilityStatus { .unsupported }
}
#endif
