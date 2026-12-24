//
//  RetrievalService.swift
//  PDFViewer
//

import Foundation
import NaturalLanguage

protocol RetrievalServiceProtocol {
    func retrieve(query: String, documentID: String, limit: Int) async throws -> [DocumentChunk]
}

struct RetrievalService: RetrievalServiceProtocol {
    private let indexService: DocumentIndexServiceProtocol

    /// Words close in meaning to a word, so "car" also finds "vehicle".
    private let relatedWords: (String) -> [String]

    init(
        indexService: DocumentIndexServiceProtocol = DocumentIndexService(),
        relatedWords: @escaping (String) -> [String] = RetrievalService.wordsLike
    ) {
        self.indexService = indexService
        self.relatedWords = relatedWords
    }

    static func wordsLike(_ word: String) -> [String] {
        let language = NLLanguageRecognizer.dominantLanguage(for: word) ?? .english
        guard let embedding = NLEmbedding.wordEmbedding(for: language) ?? NLEmbedding.wordEmbedding(for: .english) else { return [] }
        return embedding.neighbors(for: word, maximumCount: 12).filter { $0.1 < 1 }.map(\.0)
    }

    func retrieve(query: String, documentID: String, limit: Int) async throws -> [DocumentChunk] {
        let chunks = try await indexService.fetchChunks(documentID: documentID)
        guard !chunks.isEmpty else { return [] }

        let queryTokens = tokenize(query)
        guard !queryTokens.isEmpty else { return [] }

        let related = queryTokens.map { Set(relatedWords($0)) }
        let scored = chunks.map { chunk -> (DocumentChunk, Double) in
            let score = scoreChunk(chunk, queryTokens: queryTokens, related: related, query: query)
            return (chunk, score)
        }
        .filter { $0.1 > 0 }
        .sorted { lhs, rhs in
            if lhs.1 == rhs.1 { return lhs.0.pageNumber < rhs.0.pageNumber }
            return lhs.1 > rhs.1
        }

        return Array(scored.prefix(limit).map(\.0))
    }

    private func scoreChunk(_ chunk: DocumentChunk, queryTokens: [String], related: [Set<String>], query: String) -> Double {
        let text = chunk.text.lowercased()
        let normalizedQuery = query.lowercased()

        if text.contains(normalizedQuery) {
            return 10.0 + Double(normalizedQuery.count) / 100.0
        }

        let chunkTokens = Set(tokenize(chunk.text))
        // The word itself counts more than one that only means something similar.
        let matched = zip(queryTokens, related).reduce(0.0) { total, word in
            if chunkTokens.contains(word.0) { return total + 1 }
            return total + (chunkTokens.isDisjoint(with: word.1) ? 0 : 0.5)
        }
        return matched / Double(queryTokens.count)
    }

    private func tokenize(_ text: String) -> [String] {
        text
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 }
    }
}
