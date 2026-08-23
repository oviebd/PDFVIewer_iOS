//
//  RetrievalServiceTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

final class RetrievalServiceTests: XCTestCase {
    private let service = RetrievalService(indexService: MockDocumentIndexService())

    func testExactTokenMatchReturnsChunk() async throws {
        let chunks = [
            DocumentChunk(documentID: "doc-a", pageNumber: 1, text: "Termination clause details", chunkIndex: 0),
            DocumentChunk(documentID: "doc-a", pageNumber: 2, text: "Payment schedule overview", chunkIndex: 0)
        ]
        MockDocumentIndexService.stubbedChunks = chunks

        let results = try await service.retrieve(query: "termination", documentID: "doc-a", limit: 5)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results.first?.pageNumber, 1)
    }

    func testNoResultsForUnrelatedQuery() async throws {
        MockDocumentIndexService.stubbedChunks = [
            DocumentChunk(documentID: "doc-a", pageNumber: 1, text: "Hello world", chunkIndex: 0)
        ]

        let results = try await service.retrieve(query: "zzzz-not-found", documentID: "doc-a", limit: 5)
        XCTAssertTrue(results.isEmpty)
    }

    func testDocumentIsolation() async throws {
        MockDocumentIndexService.stubbedChunks = [
            DocumentChunk(documentID: "doc-a", pageNumber: 1, text: "Termination", chunkIndex: 0),
            DocumentChunk(documentID: "doc-b", pageNumber: 3, text: "Termination", chunkIndex: 0)
        ]

        let results = try await service.retrieve(query: "termination", documentID: "doc-a", limit: 5)
        XCTAssertTrue(results.allSatisfy { $0.documentID == "doc-a" })
    }

    func testRankingPrefersStrongerMatch() async throws {
        MockDocumentIndexService.stubbedChunks = [
            DocumentChunk(documentID: "doc-a", pageNumber: 1, text: "Notice period details", chunkIndex: 0),
            DocumentChunk(documentID: "doc-a", pageNumber: 2, text: "Termination termination termination", chunkIndex: 0)
        ]

        let results = try await service.retrieve(query: "termination", documentID: "doc-a", limit: 2)
        XCTAssertEqual(results.first?.pageNumber, 2)
    }
}

private final class MockDocumentIndexService: DocumentIndexServiceProtocol {
    static var stubbedChunks: [DocumentChunk] = []

    func startIndexing(
        url: URL,
        documentID: String,
        priorityPage: Int?,
        onUpdate: ((DocumentIndexStatus) -> Void)?
    ) -> Task<Void, Never> {
        Task {}
    }

    func cancelIndexing(documentID: String) {}

    func fetchChunks(documentID: String) async throws -> [DocumentChunk] {
        Self.stubbedChunks.filter { $0.documentID == documentID }
    }

    func indexStatus(documentID: String) async throws -> DocumentIndexStatus? {
        nil
    }
}
