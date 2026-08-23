//
//  ExplainUseCaseTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

final class ExplainUseCaseTests: XCTestCase {
    func testEmptySelectionThrows() async {
        let useCase = ExplainUseCase(
            aiService: MockFoundationModelsService(),
            availabilityService: MockAvailabilityService(status: .available)
        )

        do {
            _ = try await useCase.execute(selectedText: "   ", pageContext: nil)
            XCTFail("Expected empty input error")
        } catch AIServiceError.emptyInput {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testUnavailableModelThrows() async {
        let useCase = ExplainUseCase(
            aiService: MockFoundationModelsService(),
            availabilityService: MockAvailabilityService(status: .unavailable(.unknown))
        )

        do {
            _ = try await useCase.execute(selectedText: "Sample", pageContext: nil)
            XCTFail("Expected unavailable error")
        } catch AIServiceError.unavailable {
            XCTAssertTrue(true)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExplainReturnsServiceResponse() async throws {
        let useCase = ExplainUseCase(
            aiService: MockFoundationModelsService(explainResponse: "Because it defines terms."),
            availabilityService: MockAvailabilityService(status: .available)
        )

        let result = try await useCase.execute(selectedText: "Indemnity", pageContext: "Page context")
        XCTAssertEqual(result, "Because it defines terms.")
    }
}

private struct MockAvailabilityService: AIAvailabilityServiceProtocol {
    let status: AIAvailabilityStatus
    func currentStatus() -> AIAvailabilityStatus { status }
}
private struct MockFoundationModelsService: FoundationModelsServiceProtocol {
    var explainResponse: String = "Explanation"

    func explain(text: String, context: String?) async throws -> String {
        explainResponse
    }

    func summarize(text: String) async throws -> AISummaryResult {
        AISummaryResult(overview: "Overview", keyPoints: ["One"], sourcePages: [])
    }

    func answer(
        question: String,
        context: [DocumentChunk],
        conversation: [ChatMessage]
    ) async throws -> AIAnswer {
        AIAnswer(text: "Answer", sourcePages: [1])
    }
}
