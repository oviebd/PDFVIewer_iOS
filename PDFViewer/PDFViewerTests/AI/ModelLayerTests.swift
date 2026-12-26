//
//  ModelLayerTests.swift
//  PDFViewerTests
//

@testable import PDFViewer
import XCTest

final class ModelLayerTests: XCTestCase {
    private let model = FakeModel()

    // MARK: - Token budget

    func test_trimmedText_fits_inEveryScript_withAndWithoutACounter() async {
        let texts = ["Boats are reserved in the logbook. ", "船は日誌で予約します。", "预订船只请使用日志。", "x"].map { String(repeating: $0, count: 1500) }
        for canCount in [true, false] {
            model.canCount = canCount
            let budget = TokenBudget(client: model)
            for text in texts {
                let trimmed = await budget.trim(text, to: 200)
                let count = await budget.count(trimmed)
                XCTAssertLessThanOrEqual(count, 200)
                XCTAssertGreaterThan(count, 100, "Leaves too much room unused")
                XCTAssertTrue(text.hasPrefix(trimmed))
            }
        }
    }

    func test_estimate_isCautious() {
        XCTAssertGreaterThanOrEqual(TokenBudget.estimate(String(repeating: "船", count: 100)), 100)
        XCTAssertGreaterThanOrEqual(TokenBudget.estimate(String(repeating: "word ", count: 100)), 125)
    }

    func test_split_losesNothing() async {
        let words = (1 ... 3000).map { "word\($0)" }
        let pieces = await TokenBudget(client: model).split(words.joined(separator: " "), into: 500)
        XCTAssertGreaterThan(pieces.count, 5)
        XCTAssertEqual(pieces.flatMap { $0.split(separator: " ").map(String.init) }, words)
    }

    func test_pack_takesWholeTextsInOrder_andShortensOnlyTheFirst() async {
        let budget = TokenBudget(client: model)
        let text = String(repeating: "abc ", count: 100) // 100 tokens
        let packed = await budget.pack([text, text, text], to: 250)
        XCTAssertEqual(packed, [text, text])
        let first = await budget.pack([text, text], to: 50)
        XCTAssertEqual(first.count, 1)
        XCTAssertLessThan(first[0].count, text.count)
    }

    // MARK: - Languages

    func test_unsupportedLanguage_isNamed() async throws {
        await assertThrows(.unsupportedLanguage("Bangla")) { try await LanguageCheck.check("নৌকা কীভাবে সংরক্ষণ করব?", with: self.model) }
        await assertThrows(.unsupportedLanguage("Arabic")) { try await LanguageCheck.check("كيف أحجز قاربا للأسبوع القادم؟", with: self.model) }
        try await LanguageCheck.check("船をどうやって予約しますか？", with: model)
    }

    func test_shortOrOddText_isNotTurnedAway() async throws {
        for text in ["cache?", "ssh -o ServerAliveInterval=15", "Mats Lindqvist", "x² + y² = z²", "", "42"] {
            try await LanguageCheck.check(text, with: model)
        }
    }

    // MARK: - Errors

    func test_everyError_hasItsOwnMessage() {
        let errors: [AIError] = [.unavailable(.unsupported), .unavailable(.unavailable(.deviceNotEligible)), .unavailable(.unavailable(.modelNotReady)),
                                 .unavailable(.unavailable(.turnedOff)), .unavailable(.unavailable(.unknown)), .unsupportedLanguage("Bangla"),
                                 .unsupportedLanguage(nil), .noText, .unreadableScan, .cannotOpen, .tooLong, .refused, .busy, .cancelled, .failed]
        XCTAssertEqual(Set(errors.map(\.message)).count, errors.count)
        XCTAssertFalse(errors.contains { $0.message.isEmpty })
    }

    func test_tryAgain_isOfferedOnlyWhenItCanHelp() {
        XCTAssertTrue([AIError.busy, .failed, .cancelled, .unavailable(.unavailable(.modelNotReady))].allSatisfy(\.canTryAgain))
        XCTAssertFalse([AIError.unsupportedLanguage("Bangla"), .noText, .refused, .tooLong, .unavailable(.unsupported)].contains(where: \.canTryAgain))
        XCTAssertEqual(AIError(CancellationError()), .cancelled)
        XCTAssertEqual(AIError(CocoaError(.fileNoSuchFile)), .failed)
    }

    // MARK: - Device and cloud

    func test_cloud_isUsedOnlyWhenChosen() async throws {
        let cloud = FakeModel(place: .cloud)
        let on = try await ModelChooser.fake(model, cloud: cloud).run { $0.place }
        XCTAssertEqual(on, .cloud)
        let off = try await ModelChooser(device: model, cloud: cloud, wantsCloud: { false }).run { $0.place }
        XCTAssertEqual(off, .device)
        XCTAssertFalse(CloudModel.isApproved, "Needs Apple's approval and a check on a real iPhone first")
    }

    func test_withoutInternetOrQuota_theDeviceTakesOver() async throws {
        let cloud = FakeModel(place: .cloud)
        cloud.reply = { _ in throw AIError.cloudUnavailable }
        let document = FakeDocument(["Boats are green."])
        let answer = try await AnswerService(document: document, models: .fake(model, cloud: cloud)).answer("Are boats green?", currentPage: 1) { _ in }
        XCTAssertEqual(answer.place, .device)
        XCTAssertEqual(cloud.requests.count, 1)

        cloud.currentStatus = .unavailable(.unknown)
        let place = try await ModelChooser.fake(model, cloud: cloud).run { $0.place }
        XCTAssertEqual(place, .device)
    }

    func test_cloudAnswers_sayWhereTheyWereMade() async throws {
        let answer = try await AnswerService(document: FakeDocument(["Boats are green."]), models: .fake(model, cloud: FakeModel(place: .cloud)))
            .answer("Are boats green?", currentPage: 1) { _ in }
        XCTAssertEqual(answer.place, .cloud)
    }

    func test_whenAskIsUnavailable_nothingIsSent() async {
        model.currentStatus = .unavailable(.turnedOff)
        await assertThrows(.unavailable(.unavailable(.turnedOff))) { try await ModelChooser.fake(self.model).run { _ in 1 } }
        XCTAssertTrue(model.requests.isEmpty)
    }
}
