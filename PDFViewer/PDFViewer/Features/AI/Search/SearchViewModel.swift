//
//  SearchViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query: String = ""
    @Published var mode: SearchMode = .exact
    @Published private(set) var results: [AISearchResult] = []
    /// What `results` belong to.
    @Published private(set) var searchedText = ""
    @Published private(set) var state: AIFeatureState<[AISearchResult]> = .idle

    /// The result opened last, marked when you come back to the list.
    @Published var selected: UUID?

    struct Request: Equatable {
        let query: String
        let mode: SearchMode
    }

    var request: Request { Request(query: query.trimmingCharacters(in: .whitespacesAndNewlines), mode: mode) }
    private var finished: Request?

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

    /// Coming back to the same search keeps its results.
    func searchWhenTypingStops() async {
        guard request != finished else { return }
        if !request.query.isEmpty {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        search()
    }

    func search() {
        finished = nil
        task?.cancel()
        guard let documentURL else { return }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            state = .idle
            return
        }

        let mode = mode
        state = mode == .smart ? .retrieving : .preparing
        task = Task {
            do {
                let found = try await useCase.search(
                    query: trimmed,
                    mode: mode,
                    documentURL: documentURL,
                    documentID: documentID
                )
                guard !Task.isCancelled else { return }
                results = found
                searchedText = trimmed
                finished = Request(query: trimmed, mode: mode)
                state = found.isEmpty ? .empty : .success(found)
            } catch {
                // Typing on starts a new search, which has already set the state.
                guard !Task.isCancelled else { return }
                state = .error(AppStrings.AI.errorGeneric)
            }
        }
    }

    func cancel() {
        task?.cancel()
    }
}
