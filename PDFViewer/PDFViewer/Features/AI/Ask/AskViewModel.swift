//
//  AskViewModel.swift
//  PDFViewer
//
//  One conversation about a document: questions, summaries and explanations.
//

import Foundation

@MainActor
final class AskViewModel: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published var input = ""
    /// What it is doing right now, or nil.
    @Published private(set) var progress: String?
    /// The answer while it is being written.
    @Published private(set) var draft: ChatMessage?
    @Published private(set) var failure: AIError?
    /// Too long to read as a whole. Known once the text has been read.
    @Published private(set) var isLongDocument = false

    var isWorking: Bool { progress != nil }

    private let document: any DocumentTextProviding
    private let models: ModelChooser
    private let answers: AnswerService
    private let summaries: SummaryService
    private let explanations: ExplainService
    private var task: Task<Void, Never>?
    private var lastWork: Work?
    /// Changes with every request, so that a stopped one can't write into the next.
    private var current = UUID()

    private typealias Work = (AskReport) async throws -> AIAnswer

    init(document: any DocumentTextProviding, models: ModelChooser = .live, files: DocumentFiles = .shared) {
        self.document = document
        self.models = models
        answers = AnswerService(document: document, models: models)
        summaries = SummaryService(document: document, models: models, files: files)
        explanations = ExplainService(document: document, models: models)
    }

    deinit { task?.cancel() }

    /// Finds out which summaries to offer.
    func prepare(at page: Int) async {
        guard let read = try? await document.text(near: page) else { return }
        // The scanned pages that are still to come count as much as the ones read so far.
        let perPage = read.characters / max(1, read.pageCount - read.waiting)
        isLongDocument = perPage * read.pageCount > SummaryService.longDocument
    }

    // MARK: - What you can ask

    func send(on page: Int) {
        let question = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isWorking else { return }
        input = ""
        ask(question, on: page)
    }

    func ask(_ question: String, on page: Int) {
        run(question) { [answers, messages] in
            try await answers.answer(question, after: messages, currentPage: page, report: $0)
        }
    }

    func summarize(_ scope: SummaryScope, on page: Int) {
        let title = switch scope {
        case .page(let page): AppStrings.AI.summarize(page: page)
        case .pages(let pages, let title): title.map(AppStrings.AI.summarize) ?? AppStrings.AI.summarize(pages)
        case .document: AppStrings.AI.summarizeDocument
        case .overview: AppStrings.AI.whatIsItAbout
        }
        run(title) { [summaries] in try await summaries.summary(of: scope, currentPage: page, report: $0) }
    }

    func explain(_ text: String, page: Int) {
        let title = text.count > 120 ? text.prefix(120).trimmingCharacters(in: .whitespaces) + "…" : text
        run(AppStrings.AI.explain(title)) { [explanations] in try await explanations.explain(text, page: page, report: $0) }
    }

    func explainPage(_ page: Int) {
        run(AppStrings.AI.explainSimply(page: page)) { [explanations] in try await explanations.explainPage(page, report: $0) }
    }

    // MARK: - Work

    func retry() {
        guard let lastWork else { return }
        start(lastWork)
    }

    /// Keeps what was already written.
    func stop() {
        guard isWorking else { return }
        endWork()
        if var draft {
            draft.note = AppStrings.AI.stoppedEarly
            messages.append(draft)
            self.draft = nil
        } else {
            failure = .cancelled
        }
    }

    private func endWork() {
        task?.cancel()
        current = UUID()
        progress = nil
    }

    private func run(_ question: String, _ work: @escaping Work) {
        messages.append(ChatMessage(role: .user, text: question))
        lastWork = work
        start(work)
    }

    private func start(_ work: @escaping Work) {
        endWork()
        draft = nil
        failure = nil

        let status = models.status
        guard status.isAvailable else { return failure = .unavailable(status) }

        progress = AppStrings.AI.preparing
        let (request, answerID) = (current, UUID())
        let report: AskReport = { [weak self] update in
            guard let self, current == request else { return }
            switch update {
            case .progress(let text): progress = text
            case .text(let text): draft = ChatMessage(id: answerID, role: .assistant, text: text)
            }
        }
        task = Task { [weak self] in
            let result: Result<AIAnswer, AIError>
            do { result = .success(try await work(report)) } catch { result = .failure(AIError(error)) }

            guard let self, current == request else { return }
            progress = nil
            draft = nil
            switch result {
            case .success(let answer):
                messages.append(ChatMessage(id: answerID, role: .assistant, text: answer.text, sourcePages: answer.sourcePages,
                                            note: answer.note, place: answer.place))
            case .failure(let error):
                failure = error
            }
        }
    }
}
