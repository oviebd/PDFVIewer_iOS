//
//  SearchUseCase.swift
//  PDFViewer
//

import Foundation
import PDFKit

struct SearchUseCase {
    private let retrievalService: RetrievalServiceProtocol
    private let textExtractor: PDFTextExtractorProtocol

    init(
        retrievalService: RetrievalServiceProtocol = RetrievalService(),
        textExtractor: PDFTextExtractorProtocol = PDFTextExtractor()
    ) {
        self.retrievalService = retrievalService
        self.textExtractor = textExtractor
    }

    func search(
        query: String,
        mode: SearchMode,
        documentURL: URL,
        documentID: String
    ) async throws -> [AISearchResult] {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        switch mode {
        case .exact:
            return try await exactSearch(query: query, documentURL: documentURL)
        case .smart:
            return try await smartSearch(query: query, documentID: documentID)
        }
    }

    /// More than anyone reads, and it keeps a search for "e" from filling the memory.
    static let mostMatches = 500

    private func exactSearch(query: String, documentURL: URL) async throws -> [AISearchResult] {
        let work = Task.detached(priority: .userInitiated) { () -> [AISearchResult] in
            guard let document = PDFDocument(url: documentURL) else { return [] }
            var results: [AISearchResult] = []

            for pageIndex in 0 ..< document.pageCount {
                try Task.checkCancellation()
                guard let text = autoreleasepool(invoking: { document.page(at: pageIndex)?.string }) else { continue }

                for (occurrence, range) in text.ranges(ofText: query).enumerated() {
                    results.append(AISearchResult(
                        title: query,
                        snippet: Self.snippet(around: range, in: text),
                        pageNumber: pageIndex + 1,
                        highlightText: String(text[range]),
                        occurrence: occurrence
                    ))
                    if results.count == Self.mostMatches { return results }
                }
            }
            return results
        }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }

    /// The match with some words on either side, on one line.
    static func snippet(around range: Range<String.Index>, in text: String) -> String {
        var start = text.index(range.lowerBound, offsetBy: -40, limitedBy: text.startIndex) ?? text.startIndex
        var end = text.index(range.upperBound, offsetBy: 60, limitedBy: text.endIndex) ?? text.endIndex
        // Whole words only.
        if start != text.startIndex, let space = text[start ..< range.lowerBound].firstIndex(where: \.isWhitespace) { start = space }
        if end != text.endIndex, let space = text[range.upperBound ..< end].lastIndex(where: \.isWhitespace) { end = space }
        return text[start ..< end].split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func smartSearch(query: String, documentID: String) async throws -> [AISearchResult] {
        let chunks = try await retrievalService.retrieve(
            query: query,
            documentID: documentID,
            limit: 10
        )

        return chunks.map { chunk in
            let title = chunk.section ?? "Match"
            let snippet = String(chunk.text.prefix(160))
            return AISearchResult(
                title: title,
                snippet: snippet,
                pageNumber: chunk.pageNumber,
                highlightText: snippet
            )
        }
    }
}
