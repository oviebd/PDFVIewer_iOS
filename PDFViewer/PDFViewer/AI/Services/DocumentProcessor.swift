//
//  DocumentProcessor.swift
//  PDFViewer
//

import Foundation
import PDFKit

struct DocumentProcessor {
    static let chunkSize = 1000
    static let chunkOverlap = 100

    func processDocument(
        url: URL,
        documentID: String,
        priorityPage: Int? = nil
    ) throws -> [DocumentChunk] {
        guard let document = PDFDocument(url: url) else {
            throw AIServiceError.generationFailed
        }

        var allChunks: [DocumentChunk] = []
        var pageOrder = Array(0..<document.pageCount).map { $0 + 1 }

        if let priorityPage, pageOrder.contains(priorityPage) {
            pageOrder.removeAll { $0 == priorityPage }
            pageOrder.insert(priorityPage, at: 0)
        }

        for pageNumber in pageOrder {
            guard let page = document.page(at: pageNumber - 1),
                  let pageText = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !pageText.isEmpty else {
                continue
            }

            let chunks = chunkText(
                pageText,
                documentID: documentID,
                pageNumber: pageNumber
            )
            allChunks.append(contentsOf: chunks)
        }

        return allChunks
    }

    func fingerprint(for url: URL) -> String {
        guard let document = PDFDocument(url: url) else { return UUID().uuidString }
        let pageCount = document.pageCount
        let firstPageText = document.page(at: 0)?.string ?? ""
        let lastPageText = document.page(at: max(0, pageCount - 1))?.string ?? ""
        return "\(pageCount)-\(firstPageText.count)-\(lastPageText.count)"
    }

    private func chunkText(
        _ text: String,
        documentID: String,
        pageNumber: Int
    ) -> [DocumentChunk] {
        guard !text.isEmpty else { return [] }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if trimmed.count <= Self.chunkSize {
            return [
                DocumentChunk(
                    documentID: documentID,
                    pageNumber: pageNumber,
                    text: trimmed,
                    chunkIndex: 0
                )
            ]
        }

        var chunks: [DocumentChunk] = []
        var start = trimmed.startIndex
        var chunkIndex = 0

        while start < trimmed.endIndex {
            let end = trimmed.index(
                start,
                offsetBy: Self.chunkSize,
                limitedBy: trimmed.endIndex
            ) ?? trimmed.endIndex

            let slice = String(trimmed[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !slice.isEmpty {
                chunks.append(
                    DocumentChunk(
                        documentID: documentID,
                        pageNumber: pageNumber,
                        text: slice,
                        chunkIndex: chunkIndex
                    )
                )
                chunkIndex += 1
            }

            if end == trimmed.endIndex { break }
            let overlapStart = trimmed.index(end, offsetBy: -Self.chunkOverlap, limitedBy: trimmed.startIndex) ?? trimmed.startIndex
            start = overlapStart
        }

        return chunks
    }

    func makeChunksForTesting(text: String, documentID: String, pageNumber: Int) -> [DocumentChunk] {
        chunkText(text, documentID: documentID, pageNumber: pageNumber)
    }
}
