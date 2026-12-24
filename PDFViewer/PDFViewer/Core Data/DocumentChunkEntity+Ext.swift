//
//  DocumentChunkEntity+Ext.swift
//  PDFViewer
//

import CoreData
import Foundation

extension DocumentChunkEntity {
    func toDocumentChunk() -> DocumentChunk {
        DocumentChunk(
            id: UUID(uuidString: chunkID ?? "") ?? UUID(),
            documentID: documentKey ?? "",
            pageNumber: Int(pageNumber),
            text: text ?? "",
            section: section,
            chunkIndex: Int(chunkIndex)
        )
    }

    func update(from chunk: DocumentChunk) {
        chunkID = chunk.id.uuidString
        documentKey = chunk.documentID
        pageNumber = Int16(clamping: chunk.pageNumber)
        text = chunk.text
        section = chunk.section
        chunkIndex = Int16(clamping: chunk.chunkIndex)
    }
}

extension DocumentAIIndexEntity {
    func toIndexStatus() -> DocumentIndexStatus {
        DocumentIndexStatus(
            documentID: documentKey ?? "",
            pageCount: Int(pageCount),
            indexedPageCount: Int(indexedPageCount),
            fingerprint: fingerprint ?? "",
            isComplete: isComplete
        )
    }
}

extension PDFLocalDataStore {
    func replaceChunks(
        documentID: String,
        chunks: [DocumentChunk],
        fingerprint: String
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            context.perform {
                do {
                    let chunkRequest: NSFetchRequest<DocumentChunkEntity> = DocumentChunkEntity.fetchRequest()
                    chunkRequest.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    let existingChunks = try self.context.fetch(chunkRequest)
                    existingChunks.forEach { self.context.delete($0) }

                    for chunk in chunks {
                        let entity = DocumentChunkEntity(context: self.context)
                        entity.update(from: chunk)
                    }

                    let indexRequest: NSFetchRequest<DocumentAIIndexEntity> = DocumentAIIndexEntity.fetchRequest()
                    indexRequest.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    let indexEntity = try self.context.fetch(indexRequest).first ?? DocumentAIIndexEntity(context: self.context)
                    indexEntity.documentKey = documentID
                    indexEntity.fingerprint = fingerprint
                    indexEntity.pageCount = Int16(clamping: Set(chunks.map(\.pageNumber)).count)
                    indexEntity.indexedPageCount = Int16(clamping: Set(chunks.map(\.pageNumber)).count)
                    indexEntity.isComplete = true
                    indexEntity.updatedAt = Date()

                    try self.context.saveOrRollback()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func fetchChunks(documentID: String) async throws -> [DocumentChunk] {
        try await withCheckedThrowingContinuation { continuation in
            context.perform {
                do {
                    let request: NSFetchRequest<DocumentChunkEntity> = DocumentChunkEntity.fetchRequest()
                    request.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    request.sortDescriptors = [
                        NSSortDescriptor(key: "pageNumber", ascending: true),
                        NSSortDescriptor(key: "chunkIndex", ascending: true)
                    ]
                    let results = try self.context.fetch(request)
                    continuation.resume(returning: results.map { $0.toDocumentChunk() })
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func fetchIndexStatus(documentID: String) async throws -> DocumentIndexStatus? {
        try await withCheckedThrowingContinuation { continuation in
            context.perform {
                do {
                    let request: NSFetchRequest<DocumentAIIndexEntity> = DocumentAIIndexEntity.fetchRequest()
                    request.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    let result = try self.context.fetch(request).first
                    continuation.resume(returning: result?.toIndexStatus())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func deleteAIIndex(for documentID: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            context.perform {
                do {
                    let chunkRequest: NSFetchRequest<DocumentChunkEntity> = DocumentChunkEntity.fetchRequest()
                    chunkRequest.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    try self.context.fetch(chunkRequest).forEach { self.context.delete($0) }

                    let indexRequest: NSFetchRequest<DocumentAIIndexEntity> = DocumentAIIndexEntity.fetchRequest()
                    indexRequest.predicate = NSPredicate(format: "documentKey == %@", documentID)
                    try self.context.fetch(indexRequest).forEach { self.context.delete($0) }

                    try self.context.saveOrRollback()
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
