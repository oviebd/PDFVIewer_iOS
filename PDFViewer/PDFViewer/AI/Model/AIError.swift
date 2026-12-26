//
//  AIError.swift
//  PDFViewer
//
//  Everything that can go wrong with Ask, each with its own message.
//

import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum AIError: Error, Equatable {
    case unavailable(AIAvailabilityStatus)
    /// The language's name, when it is known.
    case unsupportedLanguage(String?)
    case noText
    /// Scanned pages in which no text could be recognized.
    case unreadableScan
    case cannotOpen
    case tooLong
    case refused
    case busy
    /// No internet, or today's share of the cloud model is used up. The device takes over.
    case cloudUnavailable
    case cancelled
    case failed

    var message: String {
        switch self {
        case .unavailable(let status): AIAvailabilityService.userMessage(for: status)
        case .unsupportedLanguage(let name): AppStrings.AI.unsupportedLanguage(name)
        case .noText: AppStrings.AI.noText
        case .unreadableScan: AppStrings.AI.unreadableScan
        case .cannotOpen: AppStrings.AI.cannotOpen
        case .tooLong: AppStrings.AI.tooLong
        case .refused: AppStrings.AI.refused
        case .busy, .cloudUnavailable: AppStrings.AI.busy
        case .cancelled: AppStrings.AI.stopped
        case .failed: AppStrings.AI.errorGeneric
        }
    }

    /// Whether the same thing could work a moment later.
    var canTryAgain: Bool {
        switch self {
        case .unavailable(let status): status.canOfferAsk
        case .busy, .cloudUnavailable, .cancelled, .failed: true
        case .unsupportedLanguage, .noText, .unreadableScan, .cannotOpen, .tooLong, .refused: false
        }
    }

    init(_ error: Error) {
        if let error = error as? AIError {
            self = error
        } else if error is CancellationError {
            self = .cancelled
        } else {
            self = Self.fromModel(error) ?? .failed
        }
    }

    #if canImport(FoundationModels)
    private static func fromModel(_ error: Error) -> AIError? {
        if #available(iOS 27.0, macOS 27.0, *), let known = fromNewModel(error) { return known }
        guard #available(iOS 26.0, macOS 26.0, *), let error = error as? LanguageModelSession.GenerationError else { return nil }
        switch error {
        case .exceededContextWindowSize: return .tooLong
        case .assetsUnavailable: return .unavailable(.unavailable(.modelNotReady))
        case .guardrailViolation, .refusal: return .refused
        case .unsupportedLanguageOrLocale: return .unsupportedLanguage(nil)
        case .rateLimited, .concurrentRequests: return .busy
        default: return nil
        }
    }

    @available(iOS 27.0, macOS 27.0, *)
    private static func fromNewModel(_ error: Error) -> AIError? {
        if error is PrivateCloudComputeLanguageModel.Error { return .cloudUnavailable }
        if error is SystemLanguageModel.Error { return .unavailable(.unavailable(.modelNotReady)) }
        switch error as? LanguageModelError {
        case .contextSizeExceeded: return .tooLong
        case .guardrailViolation, .refusal: return .refused
        case .rateLimited, .timeout: return .busy
        case .unsupportedLanguageOrLocale(let details):
            return .unsupportedLanguage(LanguageCheck.name(of: details.languageCode.identifier))
        default: return nil
        }
    }
    #else
    private static func fromModel(_ error: Error) -> AIError? { nil }
    #endif
}
