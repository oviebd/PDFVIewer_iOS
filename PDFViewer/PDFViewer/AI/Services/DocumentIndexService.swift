//
//  DocumentIndexService.swift
//  PDFViewer
//

import Combine
import Foundation

protocol DocumentIndexServiceProtocol {
    func startIndexing(
        url: URL,
        documentID: String,
        priorityPage: Int?,
        onUpdate: ((DocumentIndexStatus) -> Void)?
    ) -> Task<Void, Never>
    func cancelIndexing(documentID: String)
    func fetchChunks(documentID: String) async throws -> [DocumentChunk]
    func indexStatus(documentID: String) async throws -> DocumentIndexStatus?
}

final class DocumentIndexService: DocumentIndexServiceProtocol {
    private let processor = DocumentProcessor()
    private var activeTasks: [String: Task<Void, Never>] = [:]
    private let storeProvider: () throws -> PDFLocalDataStore

    init(storeProvider: @escaping () throws -> PDFLocalDataStore = { PDFLocalDataStore.shared }) {
        self.storeProvider = storeProvider
    }

    func startIndexing(
        url: URL,
        documentID: String,
        priorityPage: Int?,
        onUpdate: ((DocumentIndexStatus) -> Void)?
    ) -> Task<Void, Never> {
        cancelIndexing(documentID: documentID)

        let task = Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            do {
                let fingerprint = self.processor.fingerprint(for: url)
                let store = try self.storeProvider()

                if let existing = try await store.fetchIndexStatus(documentID: documentID),
                   existing.fingerprint == fingerprint,
                   existing.isComplete {
                    await MainActor.run {
                        onUpdate?(existing)
                    }
                    return
                }

                let chunks = try self.processor.processDocument(
                    url: url,
                    documentID: documentID,
                    priorityPage: priorityPage
                )

                try await store.replaceChunks(documentID: documentID, chunks: chunks, fingerprint: fingerprint)

                let status = DocumentIndexStatus(
                    documentID: documentID,
                    pageCount: Set(chunks.map(\.pageNumber)).count,
                    indexedPageCount: Set(chunks.map(\.pageNumber)).count,
                    fingerprint: fingerprint,
                    isComplete: true
                )

                await MainActor.run {
                    onUpdate?(status)
                }
            } catch {
                // Indexing failures should not break the reader.
            }
        }

        activeTasks[documentID] = task
        return task
    }

    func cancelIndexing(documentID: String) {
        activeTasks[documentID]?.cancel()
        activeTasks.removeValue(forKey: documentID)
    }

    func fetchChunks(documentID: String) async throws -> [DocumentChunk] {
        let store = try storeProvider()
        return try await store.fetchChunks(documentID: documentID)
    }

    func indexStatus(documentID: String) async throws -> DocumentIndexStatus? {
        let store = try storeProvider()
        return try await store.fetchIndexStatus(documentID: documentID)
    }
}
