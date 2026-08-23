//
//  SearchViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query: String = ""
    @Published var mode: SearchMode = .smart
    @Published private(set) var results: [AISearchResult] = []
    @Published private(set) var state: AIFeatureState<[AISearchResult]> = .idle

    private let documentID: String
    private let documentURL: URL?
    private let useCase: SearchUseCase
    private var task: Task<Void, Never>?

    init(documentID: String, documentURL: URL?, useCase: SearchUseCase = SearchUseCase()) {
        self.documentID = documentID
        self.documentURL = documentURL
        self.useCase = useCase
    }

    deinit {
        task?.cancel()
    }

    func search() {
        task?.cancel()
        guard let documentURL else { return }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            state = .idle
            return
        }

        state = mode == .smart ? .retrieving : .preparing
        task = Task {
            do {
                let found = try await useCase.search(
                    query: trimmed,
                    mode: mode,
                    documentURL: documentURL,
                    documentID: documentID
                )
                guard !Task.isCancelled else {
                    state = .cancelled
                    return
                }
                results = found
                state = found.isEmpty ? .empty : .success(found)
            } catch {
                state = .error(AppStrings.AI.errorGeneric)
            }
        }
    }

    func cancel() {
        task?.cancel()
    }
}
