//
//  AIAvailabilityService.swift
//  PDFViewer
//

import Foundation

struct AIAvailabilityService {
    func currentStatus() -> AIAvailabilityStatus {
        if #available(iOS 26.0, macOS 26.0, *) {
            return FoundationModelsAvailabilityChecker.currentStatus
        }
        return .unsupported
    }

    static func userMessage(for status: AIAvailabilityStatus) -> String {
        switch status {
        case .available: ""
        case .unsupported: AppStrings.AI.unsupported
        case .unavailable(.deviceNotEligible): AppStrings.AI.deviceNotEligible
        case .unavailable(.modelNotReady): AppStrings.AI.modelNotReady
        case .unavailable(.turnedOff): AppStrings.AI.turnedOff
        case .unavailable(.unknown): AppStrings.AI.unavailable
        }
    }
}

enum AIAvailabilityUnavailableReason: Equatable {
    case deviceNotEligible
    case modelNotReady
    /// Apple Intelligence is switched off in the Settings app.
    case turnedOff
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

@available(iOS 26.0, macOS 26.0, *)
enum FoundationModelsAvailabilityChecker {
    static var currentStatus: AIAvailabilityStatus {
        switch SystemLanguageModel.default.availability {
        case .available: return .available
        case .unavailable(.deviceNotEligible): return .unavailable(.deviceNotEligible)
        case .unavailable(.modelNotReady): return .unavailable(.modelNotReady)
        case .unavailable(.appleIntelligenceNotEnabled): return .unavailable(.turnedOff)
        @unknown default: return .unavailable(.unknown)
        }
    }
}
#else
enum FoundationModelsAvailabilityChecker {
    static var currentStatus: AIAvailabilityStatus { .unsupported }
}
#endif
