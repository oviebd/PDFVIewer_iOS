//
//  ExplainUseCase.swift
//  PDFViewer
//

import Foundation

struct ExplainUseCase {
    private let aiService: FoundationModelsServiceProtocol
    private let availabilityService: AIAvailabilityServiceProtocol

    init(
        aiService: FoundationModelsServiceProtocol = FoundationModelsServiceFactory.make(),
        availabilityService: AIAvailabilityServiceProtocol = AIAvailabilityService()
    ) {
        self.aiService = aiService
        self.availabilityService = availabilityService
    }

    func execute(selectedText: String, pageContext: String?) async throws -> String {
        switch availabilityService.currentStatus() {
        case .available:
            break
        case .unsupported:
            throw AIServiceError.unsupported
        case .unavailable:
            throw AIServiceError.unavailable
        }

        guard !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyInput
        }

        return try await aiService.explain(text: selectedText, context: pageContext)
    }
}
