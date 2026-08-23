//
//  AIViewModelErrorHandler.swift
//  PDFViewer
//

import Foundation

enum AIViewModelErrorHandler {
    static func applyExplainState(_ error: Error, state: inout AIFeatureState<String>) {
        apply(error: error, state: &state)
    }

    static func applySummaryState(_ error: Error, state: inout AIFeatureState<AISummaryResult>) {
        apply(error: error, state: &state)
    }

    static func applyChatState(_ error: Error, state: inout AIFeatureState<AIAnswer>) {
        apply(error: error, state: &state)
    }

    static func applySearchState(_ error: Error, state: inout AIFeatureState<[AISearchResult]>) {
        apply(error: error, state: &state)
    }

    private static func apply<T>(error: Error, state: inout AIFeatureState<T>) {
        let availabilityService = AIAvailabilityService()
        let mapped = AIErrorMapper.map(error)

        switch mapped {
        case .unsupported:
            state = .unsupported
        case .unavailable:
            state = .error(
                AIErrorMapper.userMessage(
                    for: error,
                    availability: availabilityService.currentStatus()
                )
            )
        case .emptyInput:
            state = .empty
        case .cancelled:
            state = .cancelled
        case .generationFailed:
            state = .error(AppStrings.AI.errorGeneric)
        }
    }

    static func blockedState(
        for availabilityService: AIAvailabilityServiceProtocol = AIAvailabilityService()
    ) -> AIFeatureState<String>? {
        let status = availabilityService.currentStatus()
        guard !status.isAvailable else { return nil }
        return .error(AIAvailabilityService.userMessage(for: status))
    }
}
