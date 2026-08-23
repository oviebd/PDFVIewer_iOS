//
//  DocumentProcessorTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

final class DocumentProcessorTests: XCTestCase {
    private let processor = DocumentProcessor()

    func testChunkTextPreservesPageNumber() {
        let longText = String(repeating: "Sample paragraph about contracts. ", count: 80)
        let chunks = processor.makeChunksForTesting(
            text: longText,
            documentID: "doc-1",
            pageNumber: 3
        )

        XCTAssertFalse(chunks.isEmpty)
        XCTAssertTrue(chunks.allSatisfy { $0.pageNumber == 3 })
        XCTAssertTrue(chunks.allSatisfy { $0.documentID == "doc-1" })
    }

    func testEmptyPageProducesNoChunks() {
        let chunks = processor.makeChunksForTesting(
            text: "   ",
            documentID: "doc-2",
            pageNumber: 1
        )
        XCTAssertTrue(chunks.isEmpty)
    }

    func testShortTextCreatesSingleChunk() {
        let chunks = processor.makeChunksForTesting(
            text: "Termination clause details",
            documentID: "doc-3",
            pageNumber: 2
        )
        XCTAssertEqual(chunks.count, 1)
        XCTAssertEqual(chunks.first?.chunkIndex, 0)
    }
}
