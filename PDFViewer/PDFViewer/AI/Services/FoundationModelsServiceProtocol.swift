//
//  FoundationModelsServiceProtocol.swift
//  PDFViewer
//

import Foundation

enum AIServiceError: Error, Equatable {
    case unavailable
    case unsupported
    case cancelled
    case emptyInput
    case generationFailed
}

protocol FoundationModelsServiceProtocol: Sendable {
    func explain(text: String, context: String?) async throws -> String
    func summarize(text: String) async throws -> AISummaryResult
    func answer(
        question: String,
        context: [DocumentChunk],
        conversation: [ChatMessage]
    ) async throws -> AIAnswer
}

struct FoundationModelsServiceFactory {
    static func make() -> FoundationModelsServiceProtocol {
        if #available(iOS 26.0, *) {
            #if canImport(FoundationModels)
            return LiveFoundationModelsService()
            #else
            return UnavailableFoundationModelsService()
            #endif
        }
        return UnavailableFoundationModelsService()
    }
}

struct UnavailableFoundationModelsService: FoundationModelsServiceProtocol {
    func explain(text: String, context: String?) async throws -> String {
        throw AIServiceError.unsupported
    }

    func summarize(text: String) async throws -> AISummaryResult {
        throw AIServiceError.unsupported
    }

    func answer(
        question: String,
        context: [DocumentChunk],
        conversation: [ChatMessage]
    ) async throws -> AIAnswer {
        throw AIServiceError.unsupported
    }
}
