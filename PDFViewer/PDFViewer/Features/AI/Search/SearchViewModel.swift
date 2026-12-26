//
//  SearchViewModel.swift
//  PDFViewer
//

import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    enum State: Equatable {
        case idle, searching, finished, failed
    }

    @Published var query = ""
    @Published private(set) var results = SearchResults()
    /// What `results` belong to.
    @Published private(set) var searchedText = ""
    @Published private(set) var state = State.idle
    /// How far the text of the document has been read.
    @Published private(set) var reading = ReadingProgress(stage: .notStarted)

    /// The result opened last, marked when you come back to the list.
    @Published var selected: AISearchResult.ID?

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private let document: any DocumentTextProviding
    private let service: SearchService
    private var finished: String?
    private var task: Task<Void, Never>?

    init(document: any DocumentTextProviding, url: URL?) {
        self.document = document
        service = SearchService(document: document, url: url)
    }

    deinit { task?.cancel() }

    /// Coming back to the same search keeps its results.
    func searchWhenTypingStops() async {
        guard trimmedQuery != finished else { return }
        if !trimmedQuery.isEmpty {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        search()
    }

    func search() {
        finished = nil
        guard !trimmedQuery.isEmpty else {
            task?.cancel()
            results = SearchResults()
            state = .idle
            return
        }
        state = .searching
        find(trimmedQuery)
    }

    private func find(_ query: String) {
        task?.cancel()
        task = Task {
            do {
                let found = try await service.search(query)
                guard !Task.isCancelled else { return }
                results = found
                searchedText = query
                finished = query
                state = .finished
            } catch {
                // Typing on starts a new search, which has already set the state.
                guard !Task.isCancelled else { return }
                state = .failed
            }
        }
    }

    /// Scanned pages are read while you search. Their matches join the list without starting it over.
    func followReading() async {
        var searchedAt = await document.progress()
        reading = searchedAt
        while !Task.isCancelled, reading.stage != .finished, reading.stage != .failed {
            try? await Task.sleep(for: .seconds(1))
            reading = await document.progress()
            let isNew = reading.stage == .finished || reading.stage != searchedAt.stage || reading.done >= searchedAt.done + 10
            if isNew, reading.stage != .reading, state == .finished {
                searchedAt = reading
                find(searchedText)
            }
        }
    }
}
