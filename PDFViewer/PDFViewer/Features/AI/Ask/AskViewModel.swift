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
    @Published private(set) var failure: String?

    var isWorking: Bool { progress != nil }

    private let documentID: String
    private let documentURL: URL?
    private let chat: ChatUseCase
    private let summarize: SummarizeUseCase
    private let explain: ExplainUseCase
    private let textExtractor: PDFTextExtractorProtocol
    private let availability: AIAvailabilityServiceProtocol
    private var task: Task<Void, Never>?
    private var lastWork: (progress: String, work: Work)?

    private typealias Work = () async throws -> ChatMessage

    /// The model reads a limited amount at once.
    private static let longestPage = 6000

    init(
        documentID: String,
        documentURL: URL?,
        chat: ChatUseCase = ChatUseCase(),
        summarize: SummarizeUseCase = SummarizeUseCase(),
        explain: ExplainUseCase = ExplainUseCase(),
        textExtractor: PDFTextExtractorProtocol = PDFTextExtractor(),
        availability: AIAvailabilityServiceProtocol = AIAvailabilityService()
    ) {
        self.documentID = documentID
        self.documentURL = documentURL
        self.chat = chat
        self.summarize = summarize
        self.explain = explain
        self.textExtractor = textExtractor
        self.availability = availability
    }

    deinit { task?.cancel() }

    // MARK: - What you can ask

    func send() {
        let question = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isWorking else { return }
        input = ""
        ask(question)
    }

    func ask(_ question: String) {
        run(question, progress: AppStrings.AI.retrieving) { [chat, documentID, messages] in
            let conversation = messages + [ChatMessage(role: .user, text: question)]
            let answer = try await chat.execute(question: question, documentID: documentID, conversation: conversation)
            return ChatMessage(role: .assistant, text: answer.text, sourcePages: answer.sourcePages)
        }
    }

    func summarizePage(_ page: Int) {
        run(AppStrings.AI.summarize(page: page), progress: AppStrings.AI.generating) { [self] in try await summary(.page(page)) }
    }

    func summarizeDocument() {
        run(AppStrings.AI.summarizeDocument, progress: AppStrings.AI.preparing) { [self] in try await summary(.document) }
    }

    func explain(_ text: String, page: Int) {
        let title = text.count > 120 ? text.prefix(120).trimmingCharacters(in: .whitespaces) + "…" : text
        run(AppStrings.AI.explain(title), progress: AppStrings.AI.generating) { [explain, textExtractor, documentURL] in
            let context = try documentURL.map { try textExtractor.extractNearbyContext(from: $0, pageNumber: page, maxCharacters: 1200) }
            let answer = try await explain.execute(selectedText: String(text.prefix(Self.longestPage)), pageContext: context)
            return ChatMessage(role: .assistant, text: answer, sourcePages: [page])
        }
    }

    func explainPage(_ page: Int) {
        run(AppStrings.AI.explainSimply(page: page), progress: AppStrings.AI.generating) { [explain, textExtractor, documentURL] in
            guard let documentURL else { throw AIServiceError.emptyInput }
            let text = try textExtractor.extractNearbyContext(from: documentURL, pageNumber: page, maxCharacters: Self.longestPage)
            let answer = try await explain.execute(selectedText: text, pageContext: nil)
            return ChatMessage(role: .assistant, text: answer, sourcePages: [page])
        }
    }

    // MARK: - Work

    func retry() {
        guard let lastWork else { return }
        start(lastWork.progress, lastWork.work)
    }

    func cancel() {
        task?.cancel()
        progress = nil
    }

    private func summary(_ scope: SummarizeScope) async throws -> ChatMessage {
        guard let documentURL else { throw AIServiceError.emptyInput }
        let summary = try await summarize.execute(scope: scope, documentURL: documentURL, documentID: documentID)
        let points = summary.keyPoints.map { "• \($0)" }.joined(separator: "\n")
        // A whole document has no single page to point to.
        let pages: [Int] = if case .page(let page) = scope { [page] } else { [] }
        return ChatMessage(role: .assistant, text: points.isEmpty ? summary.overview : "\(summary.overview)\n\n\(points)", sourcePages: pages)
    }

    private func run(_ question: String, progress: String, _ work: @escaping Work) {
        messages.append(ChatMessage(role: .user, text: question))
        lastWork = (progress, work)
        start(progress, work)
    }

    private func start(_ progress: String, _ work: @escaping Work) {
        task?.cancel()
        failure = nil

        let status = availability.currentStatus()
        guard status.isAvailable else {
            self.progress = nil
            failure = AIAvailabilityService.userMessage(for: status)
            return
        }

        self.progress = progress
        task = Task { [weak self] in
            do {
                let answer = try await work()
                guard !Task.isCancelled else { return }
                self?.messages.append(answer)
            } catch {
                guard !Task.isCancelled, AIErrorMapper.map(error) != .cancelled else { return }
                self?.failure = AIErrorMapper.userMessage(for: error)
            }
            self?.progress = nil
        }
    }
}
