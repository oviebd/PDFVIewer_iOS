//
//  SummarizeViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class SummarizeViewModel: ObservableObject {
    @Published private(set) var state: AIFeatureState<AISummaryResult> = .idle
    @Published var selectedScope: SummarizeScope?

    private let documentID: String
    private let documentURL: URL?
    private let useCase: SummarizeUseCase
    private var task: Task<Void, Never>?

    init(
        documentID: String,
        documentURL: URL?,
        useCase: SummarizeUseCase = SummarizeUseCase()
    ) {
        self.documentID = documentID
        self.documentURL = documentURL
        self.useCase = useCase
    }

    deinit {
        task?.cancel()
    }

    func summarizeCurrentPage(_ pageNumber: Int) {
        selectedScope = .page(pageNumber)
        run(scope: .page(pageNumber))
    }

    func summarizeSelection(_ text: String) {
        selectedScope = .selection(text)
        run(scope: .selection(text))
    }

    func summarizeDocument() {
        selectedScope = .document
        run(scope: .document)
    }

    private func run(scope: SummarizeScope) {
        task?.cancel()
        guard let documentURL else {
            state = .error(AppStrings.AI.errorGeneric)
            return
        }

        if let blocked = AIViewModelErrorHandler.blockedState() {
            state = .error(blocked.userMessage ?? AppStrings.AI.unavailable)
            return
        }

        state = scope == .document ? .preparing : .generating
        task = Task {
            do {
                let result = try await useCase.execute(
                    scope: scope,
                    documentURL: documentURL,
                    documentID: documentID
                )
                guard !Task.isCancelled else {
                    state = .cancelled
                    return
                }
                state = .success(result)
            } catch {
                AIViewModelErrorHandler.applySummaryState(error, state: &state)
            }
        }
    }

    func cancel() {
        task?.cancel()
    }
}
