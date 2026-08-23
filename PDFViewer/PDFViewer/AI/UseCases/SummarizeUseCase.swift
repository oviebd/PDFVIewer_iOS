//
//  SummarizeUseCase.swift
//  PDFViewer
//

import Foundation

struct SummarizeUseCase {
    private let aiService: FoundationModelsServiceProtocol
    private let availabilityService: AIAvailabilityServiceProtocol
    private let textExtractor: PDFTextExtractorProtocol
    private let indexService: DocumentIndexServiceProtocol

    init(
        aiService: FoundationModelsServiceProtocol = FoundationModelsServiceFactory.make(),
        availabilityService: AIAvailabilityServiceProtocol = AIAvailabilityService(),
        textExtractor: PDFTextExtractorProtocol = PDFTextExtractor(),
        indexService: DocumentIndexServiceProtocol = DocumentIndexService()
    ) {
        self.aiService = aiService
        self.availabilityService = availabilityService
        self.textExtractor = textExtractor
        self.indexService = indexService
    }

    func execute(scope: SummarizeScope, documentURL: URL, documentID: String) async throws -> AISummaryResult {
        switch availabilityService.currentStatus() {
        case .unsupported:
            throw AIServiceError.unsupported
        case .unavailable:
            throw AIServiceError.unavailable
        case .available:
            break
        }

        let text: String
        var sourcePages: [Int] = []

        switch scope {
        case .selection(let selected):
            guard !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw AIServiceError.emptyInput
            }
            text = selected
        case .page(let pageNumber):
            let pageText = try textExtractor.extractPageText(from: documentURL, pageNumber: pageNumber)
            guard !pageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw AIServiceError.emptyInput
            }
            text = pageText
            sourcePages = [pageNumber]
        case .document:
            return try await summarizeDocument(documentURL: documentURL, documentID: documentID)
        }

        var result = try await aiService.summarize(text: text)
        if !sourcePages.isEmpty {
            result = AISummaryResult(
                overview: result.overview,
                keyPoints: result.keyPoints,
                sourcePages: sourcePages
            )
        }
        return result
    }

    private func summarizeDocument(documentURL: URL, documentID: String) async throws -> AISummaryResult {
        let chunks = try await indexService.fetchChunks(documentID: documentID)
        guard !chunks.isEmpty else {
            let allText = try textExtractor.extractAllText(from: documentURL)
            guard !allText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw AIServiceError.emptyInput
            }
            var result = try await aiService.summarize(text: allText)
            return AISummaryResult(
                overview: result.overview,
                keyPoints: result.keyPoints,
                sourcePages: []
            )
        }

        let batchSize = 8
        var partialSummaries: [AISummaryResult] = []
        let grouped = Dictionary(grouping: chunks, by: { $0.pageNumber }).sorted { $0.key < $1.key }

        for batchStart in stride(from: 0, to: grouped.count, by: batchSize) {
            let batch = grouped[batchStart..<min(batchStart + batchSize, grouped.count)]
            let batchText = batch
                .map { page in page.value.map(\.text).joined(separator: "\n") }
                .joined(separator: "\n\n")
            let partial = try await aiService.summarize(text: batchText)
            partialSummaries.append(partial)
        }

        let combinedText = partialSummaries.map { summary in
            "Overview: \(summary.overview)\nKey Points:\n" + summary.keyPoints.map { "- \($0)" }.joined(separator: "\n")
        }.joined(separator: "\n\n")

        var final = try await aiService.summarize(text: combinedText)
        let pages = Array(Set(chunks.map(\.pageNumber))).sorted()
        final = AISummaryResult(
            overview: final.overview,
            keyPoints: final.keyPoints,
            sourcePages: pages
        )
        return final
    }
}
