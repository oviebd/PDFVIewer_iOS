//
//  ServiceTests.swift
//  PDFViewerTests
//
//  Answers, summaries, explanations and search, with a fake model.
//

import PDFKit
@testable import PDFViewer
import XCTest

final class AnswerServiceTests: XCTestCase {
    private let model = FakeModel()
    private let handbook = FakeDocument(QuestionSet.pages)

    func test_answer_linksToThePageItCameFrom() async throws {
        model.reply = { _ in "The Kingfisher has room for four rowers and a person who steers." }
        let reports = Reports()
        let answer = try await ask("How many people fit in the Kingfisher?", reports: reports)
        XCTAssertEqual(answer.sourcePages, [5])
        let texts = await reports.texts
        XCTAssertGreaterThan(texts.count, 1, "Shows the answer while it is written")
        XCTAssertEqual(texts.last, answer.text)
    }

    func test_notFound_hasNoPages_andIsNeverShownHalfWritten() async throws {
        for reply in ["NOT FOUND", "Not found.", "The price is not specified.", "No discount is mentioned for students.", "The text doesn't mention dogs.",
                      "The excerpts do not contain this."] {
            model.reply = { _ in reply }
            let answer = try await ask("How much is a motorboat?")
            XCTAssertEqual(answer, AIAnswer(text: AppStrings.AI.notFound), reply)
        }
        model.reply = { _ in "NOT FOUND" }
        let reports = Reports()
        _ = try await ask("How much is a motorboat?", reports: reports)
        let texts = await reports.texts
        XCTAssertEqual(texts, [])
    }

    func test_answersWithANo_areStillAnswers() async throws {
        for reply in ["No, the rules state that boats stay on land above 28 kilometres an hour.", "No. Fires are not allowed anywhere on the shore.",
                      "Nothing is paid back, except when someone moves away.", "The club does not provide towels.", "The soup does not contain nuts."] {
            model.reply = { _ in reply }
            let answer = try await ask("Is it allowed?")
            XCTAssertEqual(answer.text, reply)
        }
    }

    func test_notFound_isNotSentAlong_butTheQuestionStillHelpsToFindPages() async throws {
        let chat = [ChatMessage(role: .user, text: "Who painted the Kingfisher?"), ChatMessage(role: .assistant, text: AppStrings.AI.notFound)]
        _ = try await ask("And how heavy is it?", after: chat)
        XCTAssertFalse(model.requests[0].prompt.contains("Earlier in the conversation"))
        XCTAssertTrue(model.requests[0].prompt.contains("5 The boats"))
    }

    func test_madeUpAnswers_getNoPages() async throws {
        model.reply = { _ in "Quantum chromodynamics predicts asymptotic freedom [3], see page 99." }
        let answer = try await ask("How many people fit in the Kingfisher?")
        XCTAssertEqual(answer.sourcePages, [])
        XCTAssertFalse(answer.text.contains("[3]"))
    }

    /// Before the rebuild, the fourth question failed and so did every one after it.
    func test_twentyQuestionsInOneChat_neverOverflow() async throws {
        model.reply = { _ in String(repeating: "A long answer about the boats of the club. ", count: 40) }
        var chat: [ChatMessage] = []
        for number in 1 ... 20 {
            let question = "Question \(number): what about the boats, the oars and the weather?"
            let answer = try await ask(question, after: chat)
            chat += [ChatMessage(role: .user, text: question), ChatMessage(role: .assistant, text: answer.text)]
        }
        XCTAssertEqual(model.requests.count, 20)
        let sizes = model.requests.map { model.tokens($0.instructions + $0.prompt) + $0.longestReply }
        XCTAssertTrue(sizes.allSatisfy { $0 <= model.context })
        XCTAssertTrue(model.requests[19].prompt.contains("Question 19"))
        XCTAssertTrue(model.requests[19].prompt.contains("Question 18"))
        XCTAssertFalse(model.requests[19].prompt.contains("Question 17:"), "Only the last two exchanges are sent")
    }

    func test_chineseText_fits_withoutACounter() async throws {
        model.tokensPerCharacter = 1
        model.canCount = false
        let page = String(repeating: "会员可以提前十天预订船只，每天最多三个小时。", count: 60)
        let document = FakeDocument(Array(repeating: page, count: 10))
        _ = try await AnswerService(document: document, models: .fake(model)).answer("可以提前几天预订船只？", currentPage: 1) { _ in }
        XCTAssertEqual(model.requests.count, 1, "Fits at the first try")
    }

    func test_tooLong_isTriedOnceMore_withLessText() async throws {
        var calls = 0
        model.reply = { _ in
            calls += 1
            if calls == 1 { throw AIError.tooLong }
            return "Boats are reserved in the logbook."
        }
        _ = try await ask("How do I reserve a boat?")
        XCTAssertEqual(model.requests.count, 2)
        XCTAssertLessThan(model.requests[1].prompt.count, model.requests[0].prompt.count * 2 / 3)

        model.reply = { _ in throw AIError.tooLong }
        await assertThrows(.tooLong) { try await self.ask("How do I reserve a boat?") }
        XCTAssertEqual(model.requests.count, 4, "Once more, not forever")
    }

    func test_questionThatNamesAPage_getsThatPage() async throws {
        _ = try await ask("Summarize the table on page 9")
        XCTAssertTrue(model.requests[0].prompt.contains("9 Races and parties"))
        _ = try await ask("What does this page say?", currentPage: 4)
        XCTAssertTrue(model.requests[1].prompt.contains("4 Weather and clothing"))
    }

    func test_questionWithoutWordsToFind_getsTheOpeningPages() async throws {
        _ = try await ask("What is this about?")
        XCTAssertTrue(model.requests[0].prompt.contains("1 Membership"))
    }

    func test_partlyReadScan_saysSo() async throws {
        handbook.waiting = 89
        let answer = try await ask("How do I reserve a boat?")
        XCTAssertEqual(answer.note, AppStrings.AI.partlyRead(11, of: 100))
    }

    func test_banglaDocument_isTurnedAwayByName() async {
        let document = FakeDocument(["নৌকা সংরক্ষণ করতে হলে খাতায় নাম লিখতে হবে। প্রতিদিন সর্বোচ্চ তিন ঘণ্টা।"])
        await assertThrows(.unsupportedLanguage("Bangla")) {
            try await AnswerService(document: document, models: .fake(self.model)).answer("What is this about?", currentPage: 1) { _ in }
        }
        XCTAssertTrue(model.requests.isEmpty)
    }

    private func ask(_ question: String, after chat: [ChatMessage] = [], currentPage: Int = 1, reports: Reports = Reports()) async throws -> AIAnswer {
        try await AnswerService(document: handbook, models: .fake(model)).answer(question, after: chat, currentPage: currentPage) { reports.add($0) }
    }
}

final class ModelTextTests: XCTestCase {
    func test_marksAreTidied_butNumbersInAnAnswerStay() {
        XCTAssertEqual(ModelText.tidy("## Tours\n- **Short** round\n* Long tour"), "Tours\n• Short round\n• Long tour")
        XCTAssertEqual(ModelText.tidy("It costs 48 euros [2]. Children pay less [1][3]"), "It costs 48 euros. Children pay less")
        XCTAssertEqual(ModelText.tidy("[22] kilometres."), "[22] kilometres.")
    }
}

final class SummaryServiceTests: XCTestCase {
    private let model = FakeModel()
    private let files = DocumentFiles.temporary()

    override func setUp() { model.reply = { _ in "**A summary.**\n- One\n- Two" } }
    override func tearDown() { try? FileManager.default.removeItem(at: files.directory) }

    func test_page_isSummarized_andTidied() async throws {
        let answer = try await summary(.page(3), of: FakeDocument(QuestionSet.pages))
        XCTAssertEqual(answer, AIAnswer(text: "A summary.\n• One\n• Two", sourcePages: [3]))
        XCTAssertEqual(model.requests.count, 1)
    }

    /// Eight dense pages at once were too many before.
    func test_longDocument_isReadInPartsThatFit() async throws {
        let page = String(repeating: "The club owns nine boats and looks after them well. ", count: 55)
        let reports = Reports()
        let answer = try await summary(.document, of: FakeDocument((1 ... 24).map { "Page \($0). " + page }), reports)
        XCTAssertTrue(answer.sourcePages.isEmpty)
        XCTAssertGreaterThan(model.requests.count, 4)
        let sent = model.requests.map(\.prompt).joined()
        XCTAssertTrue((1 ... 24).allSatisfy { sent.contains("Page \($0). ") }, "Skipped a page")
        let progress = await reports.progress
        XCTAssertTrue(progress.contains(AppStrings.AI.summarizingPart(2, of: model.requests.count - 1)))
    }

    func test_notesThatDontFit_areSummarizedAgain() async throws {
        model.context = 1400
        model.reply = { String(repeating: "Note. ", count: $0.longestReply < 300 ? 140 : 20) }
        let page = String(repeating: "The club owns nine boats. ", count: 100)
        let answer = try await summary(.document, of: FakeDocument((1 ... 20).map { "Page \($0). " + page }))
        XCTAssertFalse(answer.text.isEmpty)
    }

    func test_secondTime_opensAtOnce() async throws {
        let document = FakeDocument(QuestionSet.pages)
        let first = try await summary(.document, of: document)
        let count = model.requests.count
        let second = try await summary(.document, of: document)
        XCTAssertEqual(first, second)
        XCTAssertEqual(model.requests.count, count)
    }

    func test_stoppedSummary_goesOnWhereItWas() async throws {
        let page = String(repeating: "The club owns nine boats and looks after them well. ", count: 55)
        let document = FakeDocument((1 ... 24).map { "Page \($0). " + page })
        var calls = 0
        model.reply = { _ in
            calls += 1
            if calls == 4 { throw AIError.busy }
            return "Notes."
        }
        await assertThrows(.busy) { try await self.summary(.document, of: document) }
        let before = model.requests.count
        _ = try await summary(.document, of: document)
        let prompts = model.requests.map(\.prompt)
        XCTAssertTrue(Set(prompts.prefix(before - 1)).isDisjoint(with: prompts.dropFirst(before)), "Did the same part twice")
    }

    func test_refusedPart_doesNotCostTheWholeSummary() async throws {
        let page = String(repeating: "The club owns nine boats and looks after them well. ", count: 55)
        model.reply = { if $0.prompt.contains("Page 1. ") { throw AIError.refused } else { "Notes." } }
        let answer = try await summary(.document, of: FakeDocument((1 ... 12).map { "Page \($0). " + page }))
        XCTAssertEqual(answer.text, "Notes.")
    }

    func test_chapter_readsOnlyItsPages() async throws {
        let answer = try await summary(.pages(5 ... 6, title: "Boats"), of: FakeDocument(QuestionSet.pages))
        XCTAssertEqual(answer.sourcePages, [5])
        XCTAssertTrue(model.requests[0].prompt.contains("5 The boats"))
        XCTAssertFalse(model.requests[0].prompt.contains("7 Care and repairs"))
    }

    func test_overview_isOneRequest_andSaysWhatItIsBasedOn() async throws {
        let page = String(repeating: "The club owns nine boats. ", count: 100)
        let answer = try await summary(.overview(contents: ["Membership", "The boats"]), of: FakeDocument(Array(repeating: page, count: 300)))
        XCTAssertEqual(model.requests.count, 1)
        XCTAssertTrue(model.requests[0].prompt.hasPrefix("Contents:\nMembership"))
        XCTAssertEqual(answer.note, AppStrings.AI.overviewNote)
    }

    func test_partlyReadScan_isNotSaved() async throws {
        let document = FakeDocument(QuestionSet.pages)
        document.waiting = 5
        let answer = try await summary(.document, of: document)
        XCTAssertNotNil(answer.note)
        document.waiting = 0
        let complete = try await summary(.document, of: document)
        XCTAssertNil(complete.note)
        XCTAssertGreaterThan(model.requests.count, 1)
    }

    func test_emptyPage_saysSo() async {
        await assertThrows(.noText) { try await self.summary(.page(1), of: FakeDocument([""])) }
    }

    private func summary(_ scope: SummaryScope, of document: FakeDocument, _ reports: Reports = Reports()) async throws -> AIAnswer {
        try await SummaryService(document: document, models: .fake(model), files: files).summary(of: scope, currentPage: 1) { reports.add($0) }
    }
}

final class ExplainServiceTests: XCTestCase {
    private let model = FakeModel()

    func test_selection_isExplainedWithThePageAroundIt() async throws {
        let answer = try await explain("Mill Lane", page: 9)
        XCTAssertEqual(answer.sourcePages, [9])
        XCTAssertTrue(model.requests[0].prompt.hasSuffix("Explain this text:\n\nMill Lane"))
        XCTAssertTrue(model.requests[0].prompt.contains("Neighbours have asked us"))
    }

    func test_hugeSelection_fits() async throws {
        _ = try await explain(String(repeating: "All of the book. ", count: 5000), page: 1)
        XCTAssertEqual(model.requests.count, 1)
    }

    func test_nothingToExplain_saysSo() async {
        await assertThrows(.noText) { try await self.explain("  \n ", page: 1) }
        await assertThrows(.noText) {
            try await ExplainService(document: FakeDocument([""]), models: .fake(self.model)).explainPage(1) { _ in }
        }
    }

    private func explain(_ text: String, page: Int) async throws -> AIAnswer {
        try await ExplainService(document: FakeDocument(QuestionSet.pages), models: .fake(model)).explain(text, page: page) { _ in }
    }
}

final class SearchServiceTests: XCTestCase {
    private let files = DocumentFiles.temporary()
    override func tearDown() { try? FileManager.default.removeItem(at: files.directory) }

    func test_exactMatchesFirst_thenRelatedPages() async throws {
        let results = try await search("life jacket", in: TestPDF.text(QuestionSet.pages))
        XCTAssertFalse(results.exact.isEmpty)
        XCTAssertTrue(results.exact.allSatisfy { $0.pageNumber == 4 && $0.highlightText?.lowercased() == "life jacket" })
        XCTAssertFalse(results.related.contains { $0.pageNumber == 4 }, "Listed twice")
    }

    func test_idea_isFoundWithoutTheExactWords() async throws {
        let results = try await search("reserving boats on holidays", in: TestPDF.text(QuestionSet.pages))
        XCTAssertTrue(results.exact.isEmpty)
        let first = try XCTUnwrap(results.related.first)
        XCTAssertEqual(first.pageNumber, 3)
        let page = try XCTUnwrap(PDFDocument(url: TestPDF.text(QuestionSet.pages))?.page(at: 2)?.string)
        XCTAssertEqual(page.ranges(ofText: try XCTUnwrap(first.highlightText)).count, 1, "Can't be marked on the page")
    }

    func test_scans_areSearched_butHaveNothingToMark() async throws {
        let results = try await search("harbour", in: TestPDF.scan(pages: 4))
        XCTAssertEqual(results.exact.map(\.pageNumber), [1, 2, 3, 4])
        XCTAssertNil(results.exact[0].highlightText)
    }

    func test_nothing_isNothing() async throws {
        let results = try await search("xylophone", in: TestPDF.text(QuestionSet.pages))
        XCTAssertTrue(results.isEmpty)
        let empty = try await search("  ", in: TestPDF.text(["Some words"]))
        XCTAssertTrue(empty.isEmpty)
    }

    private func search(_ query: String, in url: URL) async throws -> SearchResults {
        defer { try? FileManager.default.removeItem(at: url) }
        let document = DocumentText(documentID: UUID().uuidString, url: url, files: files, recognizer: FakeRecognizer(), shouldRest: { false })
        await document.start(at: 1)
        while await document.progress().stage != .finished { try await Task.sleep(for: .milliseconds(10)) }
        return try await SearchService(document: document, url: url).search(query)
    }
}
