//
//  LiveFoundationModelsService.swift
//  PDFViewer
//

import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
final class LiveFoundationModelsService: FoundationModelsServiceProtocol, @unchecked Sendable {
    private let explainInstructions = """
    You explain PDF content clearly and accurately. Keep explanations concise and easy to understand.
    Do not invent information that is not present in the provided text.
    """

    private let summarizeInstructions = """
    You summarize document content accurately. Provide a short overview paragraph and 3-5 key bullet points.
    Do not invent information that is not present in the provided text.
    """

    private let chatInstructions = """
    You answer questions about a PDF document using only the provided context excerpts.
    If the answer is not in the context, say you could not find it in the document.
    Do not invent page numbers or facts. Be concise and helpful.
    """

    private var chatSession: LanguageModelSession?
    private var isResponding = false

    func explain(text: String, context: String?) async throws -> String {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyInput
        }
        guard SystemLanguageModel.default.isAvailable else {
            throw AIServiceError.unavailable
        }

        let session = LanguageModelSession(instructions: explainInstructions)
        var prompt = "Explain the following text from a PDF:\n\n\"\(text)\""
        if let context, !context.isEmpty {
            prompt += "\n\nNearby page context:\n\(context)"
        }

        return try await respond(using: session, to: prompt)
    }

    func summarize(text: String) async throws -> AISummaryResult {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyInput
        }
        guard SystemLanguageModel.default.isAvailable else {
            throw AIServiceError.unavailable
        }

        let session = LanguageModelSession(instructions: summarizeInstructions)
        let prompt = """
        Summarize the following document text.

        Format your response exactly like this:
        OVERVIEW:
        [one short paragraph]

        KEY POINTS:
        - [point 1]
        - [point 2]
        - [point 3]

        Text:
        \(text)
        """

        let response = try await respond(using: session, to: prompt)
        return Self.parseSummaryResponse(response)
    }

    func answer(
        question: String,
        context: [DocumentChunk],
        conversation: [ChatMessage]
    ) async throws -> AIAnswer {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyInput
        }
        guard SystemLanguageModel.default.isAvailable else {
            throw AIServiceError.unavailable
        }

        if chatSession == nil {
            chatSession = LanguageModelSession(instructions: chatInstructions)
        }

        let contextText = ContextBuilder.buildContext(from: context)
        let history = ContextBuilder.buildConversationHistory(from: conversation, maxTurns: 6)

        let prompt = """
        \(history)

        Document excerpts:
        \(contextText)

        User question: \(question)
        """

        let response = try await respond(using: chatSession!, to: prompt)
        let sourcePages = Array(Set(context.map(\.pageNumber))).sorted()
        return AIAnswer(text: response, sourcePages: sourcePages)
    }

    private func respond(using session: LanguageModelSession, to prompt: String) async throws -> String {
        guard !isResponding else {
            throw AIServiceError.generationFailed
        }
        isResponding = true
        defer { isResponding = false }

        do {
            let response = try await session.respond(to: prompt)
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            throw AIErrorMapper.map(error)
        }
    }

    static func parseSummaryResponse(_ response: String) -> AISummaryResult {
        let lines = response.components(separatedBy: .newlines)
        var overview = ""
        var keyPoints: [String] = []
        var mode: String?

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.uppercased().hasPrefix("OVERVIEW:") {
                mode = "overview"
                let content = trimmed.dropFirst("OVERVIEW:".count).trimmingCharacters(in: .whitespaces)
                if !content.isEmpty { overview = content }
                continue
            }
            if trimmed.uppercased().hasPrefix("KEY POINTS:") {
                mode = "points"
                continue
            }
            if mode == "overview", !trimmed.isEmpty, overview.isEmpty {
                overview = trimmed
            } else if mode == "points", trimmed.hasPrefix("-") || trimmed.hasPrefix("•") {
                let point = trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
                if !point.isEmpty { keyPoints.append(point) }
            }
        }

        if overview.isEmpty {
            overview = response.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return AISummaryResult(overview: overview, keyPoints: keyPoints, sourcePages: [])
    }
}
#endif
