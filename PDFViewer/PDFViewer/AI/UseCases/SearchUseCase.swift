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

    private func exactSearch(query: String, documentURL: URL) async throws -> [AISearchResult] {
        await Task.detached(priority: .userInitiated) {
            guard let document = PDFDocument(url: documentURL) else { return [] }

            var results: [AISearchResult] = []

            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex),
                      let pageText = page.string,
                      let range = pageText.range(of: query, options: .caseInsensitive) else {
                    continue
                }

                let snippetStart = pageText.index(range.lowerBound, offsetBy: -20, limitedBy: pageText.startIndex) ?? pageText.startIndex
                let snippetEnd = pageText.index(range.upperBound, offsetBy: 20, limitedBy: pageText.endIndex) ?? pageText.endIndex
                let snippet = String(pageText[snippetStart..<snippetEnd])

                results.append(
                    AISearchResult(
                        title: query,
                        snippet: snippet,
                        pageNumber: pageIndex + 1,
                        highlightText: String(pageText[range])
                    )
                )
            }

            return results
        }.value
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
