//
//  RetrievalService.swift
//  PDFViewer
//

import Foundation

protocol RetrievalServiceProtocol {
    func retrieve(query: String, documentID: String, limit: Int) async throws -> [DocumentChunk]
}

struct RetrievalService: RetrievalServiceProtocol {
    private let indexService: DocumentIndexServiceProtocol

    init(indexService: DocumentIndexServiceProtocol = DocumentIndexService()) {
        self.indexService = indexService
    }

    func retrieve(query: String, documentID: String, limit: Int) async throws -> [DocumentChunk] {
        let chunks = try await indexService.fetchChunks(documentID: documentID)
        guard !chunks.isEmpty else { return [] }

        let queryTokens = tokenize(query)
        guard !queryTokens.isEmpty else { return [] }

        let scored = chunks.map { chunk -> (DocumentChunk, Double) in
            let score = scoreChunk(chunk, queryTokens: queryTokens, query: query)
            return (chunk, score)
        }
        .filter { $0.1 > 0 }
        .sorted { lhs, rhs in
            if lhs.1 == rhs.1 { return lhs.0.pageNumber < rhs.0.pageNumber }
            return lhs.1 > rhs.1
        }

        return Array(scored.prefix(limit).map(\.0))
    }

    private func scoreChunk(_ chunk: DocumentChunk, queryTokens: [String], query: String) -> Double {
        let text = chunk.text.lowercased()
        let normalizedQuery = query.lowercased()

        if text.contains(normalizedQuery) {
            return 10.0 + Double(normalizedQuery.count) / 100.0
        }

        let chunkTokens = Set(tokenize(chunk.text))
        let overlap = queryTokens.filter { chunkTokens.contains($0) }.count
        guard overlap > 0 else { return 0 }

        return Double(overlap) / Double(queryTokens.count)
    }

    private func tokenize(_ text: String) -> [String] {
        text
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 }
    }
}
