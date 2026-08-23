//
//  DocumentChunk.swift
//  PDFViewer
//

import Foundation

struct DocumentChunk: Identifiable, Equatable, Hashable {
    let id: UUID
    let documentID: String
    let pageNumber: Int
    let text: String
    let section: String?
    let chunkIndex: Int

    init(
        id: UUID = UUID(),
        documentID: String,
        pageNumber: Int,
        text: String,
        section: String? = nil,
        chunkIndex: Int
    ) {
        self.id = id
        self.documentID = documentID
        self.pageNumber = pageNumber
        self.text = text
        self.section = section
        self.chunkIndex = chunkIndex
    }
}

struct DocumentIndexStatus: Equatable {
    let documentID: String
    let pageCount: Int
    let indexedPageCount: Int
    let fingerprint: String
    let isComplete: Bool
}
