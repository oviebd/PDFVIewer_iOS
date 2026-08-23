//
//  AIErrorMapper.swift
//  PDFViewer
//

import Foundation

enum AIErrorMapper {
    static func map(_ error: Error) -> AIServiceError {
        if error is CancellationError {
            return .cancelled
        }

        if isModelAssetsMissing(error) {
            return .unavailable
        }

        if let aiError = error as? AIServiceError {
            return aiError
        }

        return .generationFailed
    }

    static func isModelAssetsMissing(_ error: Error) -> Bool {
        let messages = collectMessages(from: error).joined(separator: " ").lowercased()
        let indicators = [
            "modelcatalog",
            "model catalog",
            "modelmanager",
            "unifiedassetframework",
            "no underlying assets",
            "assetsunavailable",
            "model not ready",
            "apple intelligence",
            "host is not running macos 26"
        ]
        return indicators.contains { messages.contains($0) }
    }

    static func userMessage(for error: Error, availability: AIAvailabilityStatus? = nil) -> String {
        if let availability, availability != .available {
            return AIAvailabilityService.userMessage(for: availability)
        }

        if isModelAssetsMissing(error) {
            return AppStrings.AI.assetsUnavailable
        }

        if let aiError = error as? AIServiceError {
            switch aiError {
            case .unsupported:
                return AppStrings.AI.unsupported
            case .unavailable:
                return AppStrings.AI.unavailable
            case .emptyInput:
                return AppStrings.AI.emptySelection
            case .cancelled:
                return AppStrings.AI.errorGeneric
            case .generationFailed:
                return AppStrings.AI.errorGeneric
            }
        }

        return AppStrings.AI.errorGeneric
    }

    private static func collectMessages(from error: Error) -> [String] {
        var messages: [String] = [error.localizedDescription]
        let nsError = error as NSError
        messages.append(nsError.localizedFailureReason ?? "")
        messages.append(String(describing: error))

        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
            messages.append(contentsOf: collectMessages(from: underlying))
        }

        return messages.filter { !$0.isEmpty }
    }
}
