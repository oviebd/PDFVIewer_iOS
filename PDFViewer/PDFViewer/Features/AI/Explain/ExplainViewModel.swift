//
//  ExplainViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class ExplainViewModel: ObservableObject {
    @Published private(set) var state: AIFeatureState<String> = .idle
    @Published var selectedText: String = ""
    @Published var pageNumber: Int = 1

    private let useCase: ExplainUseCase
    private let textExtractor: PDFTextExtractorProtocol
    private var task: Task<Void, Never>?

    init(useCase: ExplainUseCase = ExplainUseCase(), textExtractor: PDFTextExtractorProtocol = PDFTextExtractor()) {
        self.useCase = useCase
        self.textExtractor = textExtractor
    }

    deinit {
        task?.cancel()
    }

    func configure(selectedText: String, pageNumber: Int, documentURL: URL?) {
        self.selectedText = selectedText
        self.pageNumber = pageNumber
        if selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            state = .empty
        } else {
            state = .idle
        }
    }

    func explain(documentURL: URL?) {
        task?.cancel()
        guard !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            state = .empty
            return
        }

        if let blocked = AIViewModelErrorHandler.blockedState() {
            state = blocked
            return
        }

        state = .generating
        task = Task {
            do {
                var pageContext: String?
                if let documentURL {
                    pageContext = try textExtractor.extractNearbyContext(
                        from: documentURL,
                        pageNumber: pageNumber,
                        maxCharacters: 1200
                    )
                }
                let explanation = try await useCase.execute(
                    selectedText: selectedText,
                    pageContext: pageContext
                )
                guard !Task.isCancelled else {
                    state = .cancelled
                    return
                }
                state = .success(explanation)
            } catch {
                AIViewModelErrorHandler.applyExplainState(error, state: &state)
            }
        }
    }

    func cancel() {
        task?.cancel()
        state = .cancelled
    }
}
