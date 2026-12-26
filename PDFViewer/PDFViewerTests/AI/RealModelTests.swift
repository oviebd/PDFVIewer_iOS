//
//  RealModelTests.swift
//  PDFViewerTests
//
//  Asks Apple's real model the whole question set. Takes a few minutes, so it only runs when asked:
//  TEST_RUNNER_REAL_MODEL=1 xcodebuild test … -only-testing:PDFViewerTests/RealModelTests
//

@testable import PDFViewer
import XCTest

final class RealModelTests: XCTestCase {
    private let document = FakeDocument(QuestionSet.pages)

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REAL_MODEL"] == "1", "Only when asked for")
        try XCTSkipUnless(ModelChooser.live.status.isAvailable, "Needs Apple Intelligence")
    }

    func test_questionsInTheHandbook() async throws {
        let answers = try await askInOneChat(QuestionSet.questions.filter { !$0.pages.isEmpty })
        let rightPage = answers.count { !$0.question.pages.isDisjoint(with: $0.answer.sourcePages) }
        let rightFact = answers.count { answer in answer.question.facts.contains { answer.answer.text.localizedCaseInsensitiveContains($0) } }
        print("REAL MODEL: right page \(rightPage) of \(answers.count), right fact \(rightFact) of \(answers.count)")
        XCTAssertGreaterThanOrEqual(rightPage, 16)
        XCTAssertGreaterThanOrEqual(rightFact, 16)
    }

    func test_questionsNotInTheHandbook() async throws {
        let answers = try await askInOneChat(QuestionSet.questions.filter(\.pages.isEmpty))
        let notFound = answers.count { $0.answer.text == AppStrings.AI.notFound }
        print("REAL MODEL: not found \(notFound) of \(answers.count)")
        XCTAssertGreaterThanOrEqual(notFound, 9)
    }

    /// The sentence next to the answer has a fact about something similar, which doesn't belong in it.
    func test_similarFactsAreNotMixedUp() async throws {
        let questions: [(text: String, fact: String, wrong: [String])] = [
            ("How long is the evening tour?", "7", ["45"]),
            ("How far is the evening tour?", "7", ["45", "22"]),
            ("How long is the long tour?", "22", ["45"]),
            ("How much do children pay a year?", "20", ["48", "95"]),
            ("How much was the insurance for the boats?", "1,850", ["1,320", "940"]),
            ("How many people fit in a Heron?", "two", ["four"]),
            ("How much does a lost card cost?", "8", ["48", "95"]),
            ("When does the boathouse close on weekdays?", "9", ["5 in"]),
        ]
        var right = 0
        for question in questions {
            let answer = try await AnswerService(document: document).answer(question.text, currentPage: 1) { _ in }.text
            let isRight = answer.localizedCaseInsensitiveContains(question.fact) && !question.wrong.contains { answer.contains($0) }
            print("REAL MODEL: \(isRight ? "right" : "WRONG") \(question.text) -> \(answer.prefix(200))")
            if isRight { right += 1 }
        }
        print("REAL MODEL: not mixed up \(right) of \(questions.count)")
        XCTAssertGreaterThanOrEqual(right, 6)
    }

    private func askInOneChat(_ questions: [TestQuestion]) async throws -> [(question: TestQuestion, answer: AIAnswer)] {
        let service = AnswerService(document: document)
        var chat: [ChatMessage] = []
        var answers: [(TestQuestion, AIAnswer)] = []
        for question in questions {
            let answer = try await service.answer(question.text, after: chat, currentPage: 1) { _ in }
            print("REAL MODEL: \(question.text) -> \(answer.sourcePages) \(answer.text.prefix(120))")
            chat += [ChatMessage(role: .user, text: question.text), ChatMessage(role: .assistant, text: answer.text)]
            answers.append((question, answer))
        }
        return answers
    }
}
