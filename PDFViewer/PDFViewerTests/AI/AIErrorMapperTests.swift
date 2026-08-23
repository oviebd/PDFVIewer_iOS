//
//  AIErrorMapperTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

final class AIErrorMapperTests: XCTestCase {
    func testModelCatalogErrorMapsToUnavailable() {
        let error = NSError(
            domain: "com.apple.UnifiedAssetFramework",
            code: 5000,
            userInfo: [
                NSLocalizedFailureReasonErrorKey: "There are no underlying assets for consistency token for asset set com.apple.modelcatalog"
            ]
        )

        XCTAssertEqual(AIErrorMapper.map(error), .unavailable)
        XCTAssertTrue(AIErrorMapper.userMessage(for: error).contains("On-device AI models aren't available yet"))
    }

    func testCancellationMapsToCancelled() {
        XCTAssertEqual(AIErrorMapper.map(CancellationError()), .cancelled)
    }
}
