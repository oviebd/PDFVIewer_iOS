//
//  AskViewModelTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

@MainActor
final class AskViewModelTests: XCTestCase {
    private let model = FakeModel()
    private let files = DocumentFiles.temporary()

    override func tearDown() async throws { try? FileManager.default.removeItem(at: files.directory) }

    func test_question_isAnsweredWithItsPages() async {
        model.reply = { _ in "The Kingfisher has room for four rowers." }
        let sut = makeSUT()
        sut.input = "  How many fit in the Kingfisher?  "
        sut.send(on: 1)
        XCTAssertTrue(sut.isWorking)
        XCTAssertEqual(sut.input, "")
        await finish(sut)

        XCTAssertEqual(sut.messages.map(\.text), ["How many fit in the Kingfisher?", "The Kingfisher has room for four rowers."])
        XCTAssertEqual(sut.messages.last?.sourcePages, [5])
    }

    func test_answer_growsWhileItIsWritten_andKeepsItsPlace() async throws {
        model.delay = .milliseconds(60)
        let sut = makeSUT()
        sut.ask("Boats?", on: 1)
        try await until { sut.draft != nil }
        let id = sut.draft?.id
        XCTAssertTrue(sut.isWorking)
        await finish(sut)
        XCTAssertNil(sut.draft)
        XCTAssertEqual(sut.messages.last?.id, id, "Would jump in the list")
    }

    func test_emptyQuestion_isNotSent() {
        let sut = makeSUT()
        sut.input = "  \n "
        sut.send(on: 1)
        XCTAssertFalse(sut.isWorking)
        XCTAssertTrue(sut.messages.isEmpty)
    }

    func test_followUp_isSentWithTheConversationSoFar() async {
        let sut = makeSUT()
        sut.ask("First about boats", on: 1)
        await finish(sut)
        sut.ask("Second about oars", on: 1)
        await finish(sut)
        XCTAssertTrue(model.requests[1].prompt.contains("Reader: First about boats\nYou: An answer."))
    }

    func test_summaryAndExplanation_joinTheSameConversation() async {
        let sut = makeSUT()
        sut.summarize(.page(3), on: 3)
        await finish(sut)
        sut.explain("Mill Lane", page: 9)
        await finish(sut)
        sut.explainPage(8)
        await finish(sut)
        XCTAssertEqual(sut.messages.count, 6)
        XCTAssertEqual(sut.messages.filter { $0.role == .assistant }.map(\.sourcePages), [[3], [9], [8]])
    }

    func test_failure_canBeTriedAgain_withoutRepeatingTheQuestion() async {
        var calls = 0
        model.reply = { _ in
            calls += 1
            if calls == 1 { throw AIError.busy }
            return "Now it works."
        }
        let sut = makeSUT()
        sut.ask("Boats?", on: 1)
        await finish(sut)
        XCTAssertEqual(sut.failure, .busy)
        XCTAssertEqual(sut.messages.map(\.text), ["Boats?"])

        sut.retry()
        await finish(sut)
        XCTAssertNil(sut.failure)
        XCTAssertEqual(sut.messages.map(\.text), ["Boats?", "Now it works."])
    }

    func test_stoppingBeforeTheFirstWord_saysSo() async throws {
        let sut = makeSUT()
        sut.ask("Boats?", on: 1)
        sut.stop()
        XCTAssertFalse(sut.isWorking)
        XCTAssertEqual(sut.failure, .cancelled)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(sut.messages.map(\.text), ["Boats?"], "An answer came after stopping")
    }

    func test_stoppingHalfway_keepsWhatWasWritten() async throws {
        model.delay = .milliseconds(300)
        let sut = makeSUT()
        sut.ask("Boats?", on: 1)
        try await until { sut.draft != nil }
        sut.stop()
        XCTAssertEqual(sut.messages.last?.note, AppStrings.AI.stoppedEarly)
        XCTAssertNil(sut.failure)
        XCTAssertNil(sut.draft)
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(sut.messages.count, 2)
    }

    func test_quickSwitching_onlyTheLastAnswerArrives() async {
        model.delay = .milliseconds(30)
        model.reply = { $0.prompt.contains("Question: Third") ? "Third answer." : "Wrong answer." }
        let sut = makeSUT()
        sut.ask("First boats", on: 1)
        sut.ask("Second boats", on: 1)
        sut.ask("Third boats", on: 1)
        await finish(sut)
        try? await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(sut.messages.filter { $0.role == .assistant }.map(\.text), ["Third answer."])
    }

    func test_questionDuringReading_waits_thenIsAnswered() async throws {
        let recognizer = FakeRecognizer()
        recognizer.delay = .milliseconds(30)
        let url = try TestPDF.scan(pages: 4)
        defer { try? FileManager.default.removeItem(at: url) }
        let document = DocumentText(documentID: "scan", url: url, files: files, recognizer: recognizer, shouldRest: { false })
        let sut = AskViewModel(document: document, models: .fake(model), files: files)
        sut.ask("What about the harbour?", on: 1)
        XCTAssertEqual(sut.progress, AppStrings.AI.preparing)
        await finish(sut)
        XCTAssertEqual(sut.messages.last?.text, "An answer.")
        XCTAssertTrue(model.requests[0].prompt.contains("Recognized words of page"), "Was sent without the document's text")
    }

    func test_whenAskIsUnavailable_itSaysWhy() {
        model.currentStatus = .unavailable(.modelNotReady)
        let sut = makeSUT()
        sut.ask("Hello?", on: 1)
        XCTAssertFalse(sut.isWorking)
        XCTAssertEqual(sut.failure?.message, AppStrings.AI.modelNotReady)
    }

    func test_longDocument_isNoticed() async {
        let short = makeSUT()
        await short.prepare(at: 1)
        XCTAssertFalse(short.isLongDocument)
        let long = AskViewModel(document: FakeDocument(Array(repeating: String(repeating: "words ", count: 400), count: 60)), models: .fake(model), files: files)
        await long.prepare(at: 1)
        XCTAssertTrue(long.isLongDocument)
    }

    func test_chapters_coverTheirPages() {
        let entries = [(0, "One", 3, 0), (1, "One A", 5, 1), (2, "Two", 10, 0), (3, "Three", 10, 0), (4, "Four", 20, 0)]
            .map { OutlineEntry(id: $0.0, title: $0.1, page: $0.2, depth: $0.3, chapter: 0) }
        XCTAssertEqual(Chapter.list(from: entries, pageCount: 30).map(\.pages), [3 ... 9, 10 ... 10, 10 ... 19, 20 ... 30])
        let book = [(0, "The book", 1, 0), (1, "One", 2, 1), (2, "Two", 8, 1)]
            .map { OutlineEntry(id: $0.0, title: $0.1, page: $0.2, depth: $0.3, chapter: 0) }
        XCTAssertEqual(Chapter.list(from: book, pageCount: 12).map(\.title), ["One", "Two"])
        XCTAssertEqual(Chapter.list(from: [], pageCount: 12), [])
    }

    func test_longChapter_offersItsSections() {
        let entries = [(0, "Preface", 1, 0), (1, "Part I", 10, 0), (2, "Chapter 1", 12, 1), (3, "1.1", 13, 2), (4, "1.2", 50, 2),
                       (5, "Chapter 2", 90, 1), (6, "Part II", 120, 0)]
            .map { OutlineEntry(id: $0.0, title: $0.1, page: $0.2, depth: $0.3, chapter: 0) }
        let chapters = Chapter.list(from: entries, pageCount: 150)
        XCTAssertEqual(chapters.map(\.title), ["Preface", "Part I", "Part II"])
        XCTAssertEqual(chapters[1].sections.map(\.pages), [12 ... 89, 90 ... 119])
        let current = { Chapter.current(in: chapters, at: $0)?.title }
        XCTAssertEqual([5, 20, 60, 100, 130].map(current), ["Preface", "1.1", "1.2", "Chapter 2", "Part II"])
        XCTAssertNil(current(11), "Between the start of a long part and its first chapter")
    }

    // MARK: - Helpers

    private func makeSUT() -> AskViewModel {
        AskViewModel(document: FakeDocument(QuestionSet.pages), models: .fake(model), files: files)
    }

    private func finish(_ sut: AskViewModel) async {
        try? await until { !sut.isWorking }
        XCTAssertFalse(sut.isWorking, "Never finished")
    }

    private func until(_ condition: () -> Bool) async throws {
        for _ in 0 ..< 500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(condition())
    }
}
