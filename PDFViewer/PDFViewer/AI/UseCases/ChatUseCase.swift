//
//  ChatUseCase.swift
//  PDFViewer
//

import Foundation

struct ChatUseCase {
    private let aiService: FoundationModelsServiceProtocol
    private let availabilityService: AIAvailabilityServiceProtocol
    private let retrievalService: RetrievalServiceProtocol

    init(
        aiService: FoundationModelsServiceProtocol = FoundationModelsServiceFactory.make(),
        availabilityService: AIAvailabilityServiceProtocol = AIAvailabilityService(),
        retrievalService: RetrievalServiceProtocol = RetrievalService()
    ) {
        self.aiService = aiService
        self.availabilityService = availabilityService
        self.retrievalService = retrievalService
    }

    func execute(
        question: String,
        documentID: String,
        conversation: [ChatMessage]
    ) async throws -> AIAnswer {
        switch availabilityService.currentStatus() {
        case .unsupported:
            throw AIServiceError.unsupported
        case .unavailable:
            throw AIServiceError.unavailable
        case .available:
            break
        }

        let chunks = try await retrievalService.retrieve(
            query: question,
            documentID: documentID,
            limit: 6
        )

        return try await aiService.answer(
            question: question,
            context: chunks,
            conversation: conversation
        )
    }
}
