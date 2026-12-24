//
//  AskViewModelTests.swift
//  PDFViewerTests
//

import XCTest
@testable import PDFViewer

@MainActor
final class AskViewModelTests: XCTestCase {
    func test_question_isAnsweredWithItsPages() async {
        let service = StubAI()
        let sut = makeSUT(service)

        sut.input = "  What is a cache?  "
        sut.send()
        XCTAssertTrue(sut.isWorking)
        XCTAssertEqual(sut.input, "")
        await finish(sut)

        XCTAssertEqual(sut.messages.map(\.text), ["What is a cache?", "Answer 1"])
        XCTAssertEqual(sut.messages.last?.sourcePages, [4, 9])
    }

    func test_followUp_isSentWithTheConversationSoFar() async {
        let service = StubAI()
        let sut = makeSUT(service)

        sut.ask("First")
        await finish(sut)
        sut.ask("Second")
        await finish(sut)

        let conversation = await service.log.conversations.last
        XCTAssertEqual(conversation, ["First", "Answer 1", "Second"])
    }

    func test_emptyQuestion_isNotSent() {
        let sut = makeSUT(StubAI())
        sut.input = "  \n "
        sut.send()
        XCTAssertFalse(sut.isWorking)
        XCTAssertTrue(sut.messages.isEmpty)
    }

    func test_summaryAndExplanation_joinTheSameConversation() async {
        let sut = makeSUT(StubAI())

        sut.summarizePage(3)
        await finish(sut)
        sut.explain("Indemnity", page: 7)
        await finish(sut)
        sut.explainPage(8)
        await finish(sut)

        XCTAssertEqual(sut.messages.count, 6)
        XCTAssertEqual(sut.messages[1].text, "Overview\n\n• One\n• Two")
        XCTAssertEqual(sut.messages[1].sourcePages, [3])
        XCTAssertEqual(sut.messages[3].sourcePages, [7])
        XCTAssertEqual(sut.messages[5].sourcePages, [8])
    }

    func test_documentSummary_pointsToNoSinglePage() async {
        let sut = makeSUT(StubAI())
        sut.summarizeDocument()
        await finish(sut)
        XCTAssertEqual(sut.messages.last?.sourcePages, [])
        XCTAssertNil(sut.failure)
    }

    func test_failure_canBeTriedAgain_withoutRepeatingTheQuestion() async {
        let service = StubAI(failures: 1)
        let sut = makeSUT(service)

        sut.ask("Why?")
        await finish(sut)
        XCTAssertNotNil(sut.failure)
        XCTAssertEqual(sut.messages.map(\.text), ["Why?"])

        sut.retry()
        await finish(sut)
        XCTAssertNil(sut.failure)
        XCTAssertEqual(sut.messages.map(\.text), ["Why?", "Answer 2"])
    }

    func test_stopping_dropsTheAnswer() async throws {
        let sut = makeSUT(StubAI(delay: .milliseconds(80)))
        sut.ask("Slow")
        sut.cancel()
        XCTAssertFalse(sut.isWorking)

        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(sut.messages.map(\.text), ["Slow"])
        XCTAssertNil(sut.failure)
    }

    func test_whenAskIsUnavailable_itSaysWhy() {
        let sut = makeSUT(StubAI(), status: .unavailable(.modelNotReady))
        sut.ask("Hello?")
        XCTAssertFalse(sut.isWorking)
        XCTAssertEqual(sut.failure, AppStrings.AI.modelNotReady)
    }

    // MARK: - Helpers

    private func makeSUT(_ service: StubAI, status: AIAvailabilityStatus = .available) -> AskViewModel {
        let availability = StubAvailability(status: status)
        return AskViewModel(
            documentID: "book",
            documentURL: URL(filePath: "/book.pdf"),
            chat: ChatUseCase(aiService: service, availabilityService: availability, retrievalService: StubRetrieval()),
            summarize: SummarizeUseCase(aiService: service, availabilityService: availability,
                                        textExtractor: StubText(), indexService: StubIndex()),
            explain: ExplainUseCase(aiService: service, availabilityService: availability),
            textExtractor: StubText(),
            availability: availability
        )
    }

    private func finish(_ sut: AskViewModel) async {
        for _ in 0 ..< 300 where sut.isWorking { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertFalse(sut.isWorking, "Never finished")
    }
}

private struct StubAvailability: AIAvailabilityServiceProtocol {
    let status: AIAvailabilityStatus
    func currentStatus() -> AIAvailabilityStatus { status }
}

private struct StubAI: FoundationModelsServiceProtocol {
    actor Log {
        var conversations: [[String]] = []
        func add(_ conversation: [ChatMessage]) -> Int {
            conversations.append(conversation.map(\.text))
            return conversations.count
        }
    }

    let log = Log()
    var failures = 0
    var delay: Duration = .zero

    func explain(text: String, context: String?) async throws -> String { "Explained \(text)" }

    func summarize(text: String) async throws -> AISummaryResult {
        AISummaryResult(overview: "Overview", keyPoints: ["One", "Two"], sourcePages: [])
    }

    func answer(question: String, context: [DocumentChunk], conversation: [ChatMessage]) async throws -> AIAnswer {
        let count = await log.add(conversation)
        try await Task.sleep(for: delay)
        if count <= failures { throw AIServiceError.generationFailed }
        return AIAnswer(text: "Answer \(count)", sourcePages: [4, 9])
    }
}

private struct StubRetrieval: RetrievalServiceProtocol {
    func retrieve(query: String, documentID: String, limit: Int) async throws -> [DocumentChunk] { [] }
}

private struct StubText: PDFTextExtractorProtocol {
    func extractPageText(from url: URL, pageNumber: Int) throws -> String { "Text of page \(pageNumber)" }
    func extractAllText(from url: URL) throws -> String { "Whole text" }
    func extractNearbyContext(from url: URL, pageNumber: Int, maxCharacters: Int) throws -> String { "Near \(pageNumber)" }
}

private final class StubIndex: DocumentIndexServiceProtocol {
    func startIndexing(url: URL, documentID: String, priorityPage: Int?, onUpdate: ((DocumentIndexStatus) -> Void)?) -> Task<Void, Never> { Task {} }
    func cancelIndexing(documentID: String) {}
    func fetchChunks(documentID: String) async throws -> [DocumentChunk] { [] }
    func indexStatus(documentID: String) async throws -> DocumentIndexStatus? { nil }
}
