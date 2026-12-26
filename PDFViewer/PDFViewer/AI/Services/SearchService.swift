//
//  SearchService.swift
//  PDFViewer
//

import Foundation
import PDFKit

struct SearchResults: Equatable, Sendable {
    var exact: [AISearchResult] = []
    /// Pages that fit the words without containing them exactly.
    var related: [AISearchResult] = []

    var isEmpty: Bool { exact.isEmpty && related.isEmpty }
}

/// Finds words in the document. Works on every device, with or without Apple Intelligence.
struct SearchService {
    let document: any DocumentTextProviding
    let url: URL?

    /// More than anyone reads, and it keeps a search for "e" from filling the memory.
    static let mostMatches = 500
    private static let mostRelated = 8

    func search(_ query: String) async throws -> SearchResults {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return SearchResults() }
        // Works on what has been read so far. More scanned pages join later.
        let recognized = await document.recognizedPages()
        try Task.checkCancellation()
        let exact = try await exactMatches(query, recognized: recognized)

        let listed = Set(exact.map(\.pageNumber))
        let passages = exact.count < Self.mostMatches ? await document.passages(for: query, after: nil, limit: 40) : []
        try Task.checkCancellation()
        var pages = Set<Int>()
        let related = passages
            .filter { !listed.contains($0.page) && pages.insert($0.page).inserted }
            .prefix(Self.mostRelated)
            .map { Self.related($0, to: query) }
        return SearchResults(exact: exact, related: Array(related))
    }

    private func exactMatches(_ query: String, recognized: [Int: String]) async throws -> [AISearchResult] {
        let work = Task.detached(priority: .userInitiated) { () -> [AISearchResult] in
            guard let file = url.flatMap(PDFDocument.init) else { return [] }
            var results: [AISearchResult] = []
            for index in 0 ..< file.pageCount {
                try Task.checkCancellation()
                let scan = recognized[index + 1]
                guard let text = scan ?? autoreleasepool(invoking: { file.page(at: index)?.string }) else { continue }
                for (occurrence, range) in text.ranges(ofText: query).enumerated() {
                    results.append(AISearchResult(snippet: Self.snippet(around: range, in: text), pageNumber: index + 1,
                                                  // The file has no text to mark on a scanned page.
                                                  highlightText: scan == nil ? String(text[range]) : nil, occurrence: occurrence))
                    if results.count == Self.mostMatches { return results }
                }
            }
            return results
        }
        return try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
    }

    /// The match with some words on either side, on one line.
    static func snippet(around range: Range<String.Index>, in text: String) -> String {
        var start = text.index(range.lowerBound, offsetBy: -40, limitedBy: text.startIndex) ?? text.startIndex
        var end = text.index(range.upperBound, offsetBy: 60, limitedBy: text.endIndex) ?? text.endIndex
        // Whole words only.
        if start != text.startIndex, let space = text[start ..< range.lowerBound].firstIndex(where: \.isWhitespace) { start = space }
        if end != text.endIndex, let space = text[range.upperBound ..< end].lastIndex(where: \.isWhitespace) { end = space }
        return oneLine(text[start ..< end])
    }

    /// Shows and marks the line that has the most of the words.
    private static func related(_ passage: Passage, to query: String) -> AISearchResult {
        let wanted = Set(PassageIndex.words(in: query))
        let lines = passage.text.split(whereSeparator: \.isNewline)
        let shared = lines.map { wanted.intersection(PassageIndex.words(in: String($0))).count }
        let best = shared.max().flatMap(shared.firstIndex) ?? 0
        let line = lines.isEmpty ? "" : lines[best]
        return AISearchResult(snippet: oneLine(lines.dropFirst(best).prefix(3).joined(separator: " ").prefix(180)), pageNumber: passage.page,
                              highlightText: line.count > 200 ? String(line.prefix(200)) : String(line))
    }

    private static func oneLine(_ text: some StringProtocol) -> String { text.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}
