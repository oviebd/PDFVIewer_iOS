//
//  SummaryService.swift
//  PDFViewer
//

import Foundation

enum SummaryScope: Equatable, Sendable {
    case page(Int)
    /// A chapter, or a stretch of a document without chapters.
    case pages(ClosedRange<Int>, title: String?)
    case document
    /// A long document judged by its contents list and opening pages.
    case overview(contents: [String])

    var key: String {
        switch self {
        case .page(let page): "page \(page)"
        case .pages(let pages, _): "pages \(pages.lowerBound)-\(pages.upperBound)"
        case .document: "document"
        case .overview: "overview"
        }
    }
}

/// Summarizes text of any length: each part on its own, then the parts together.
struct SummaryService {
    let document: any DocumentTextProviding
    var models = ModelChooser.live
    var files = DocumentFiles.shared

    /// About 40 dense pages. Reading more than that takes minutes.
    static let longDocument = 110_000

    private static let style = """
    First write one short paragraph that says what the text is about. Then write three to five key points, \
    each on its own line starting with "- ". No headings and no introduction. Use only what the text says. \
    Write in the language of the text.
    """
    private static let partInstructions = """
    You take notes on one part of a longer document. Write at most four sentences with the most important facts, names and numbers. \
    Use only what the text says. Write in the language of the text.
    """
    private static let longestReply = 550
    private static let longestNotes = 220

    /// Opens at once when it was made before.
    func summary(of scope: SummaryScope, currentPage: Int, report: AskReport) async throws -> AIAnswer {
        await report(.progress(AppStrings.AI.preparing))
        let fingerprint = await document.fingerprint()
        if let saved = saved(fingerprint).finished[scope.key] { return answer(saved.text, scope, saved.place) }

        let (pages, note) = try await text(for: scope, currentPage: currentPage, report)
        guard !pages.isEmpty else { throw AIError.noText }

        let result = try await models.run { client in
            try await LanguageCheck.check(pages.prefix(3).map(\.text).joined(separator: "\n"), with: client)
            return try await TokenBudget.fitting(client) { budget in
                let text = try await write(pages, scope, budget, fingerprint, report)
                return answer(text, scope, client.place, note)
            }
        }
        // Part of a scan is not worth keeping as the summary of all of it.
        if note == nil {
            var all = saved(fingerprint)
            all.finished[scope.key] = .init(text: result.text, place: result.place)
            all.parts = [:]
            files.save(all, for: document.documentID)
        }
        return result
    }

    private func answer(_ text: String, _ scope: SummaryScope, _ place: ModelPlace, _ note: String? = nil) -> AIAnswer {
        var answer = AIAnswer(text: text, note: note, place: place)
        switch scope {
        case .page(let page): answer.sourcePages = [page]
        case .pages(let pages, _): answer.sourcePages = [pages.lowerBound]
        case .document: break // no single page to point to
        case .overview: answer.note = AppStrings.AI.overviewNote
        }
        return answer
    }

    private func saved(_ fingerprint: String) -> SavedSummaries {
        if let saved = files.summaries(for: document.documentID), saved.fingerprint == fingerprint { return saved }
        return SavedSummaries(fingerprint: fingerprint)
    }

    // MARK: - Text

    private func text(for scope: SummaryScope, currentPage: Int, _ report: AskReport) async throws -> (pages: [PageText], note: String?) {
        switch scope {
        case .page(let page):
            return (try await document.text(ofPages: page ... page), nil)
        case .pages(let range, _):
            // Page by page, so that a scan shows how far it is.
            var pages: [PageText] = []
            for page in range {
                try Task.checkCancellation()
                await report(.progress(AppStrings.AI.readingPage(page - range.lowerBound + 1, of: range.count)))
                pages += try await document.text(ofPages: page ... page)
            }
            return (pages, nil)
        case .document:
            let read = try await document.text(near: currentPage)
            return (read.pages, read.waiting > 0 ? AppStrings.AI.partlyRead(read.pageCount - read.waiting, of: read.pageCount) : nil)
        case .overview(let contents):
            let read = try await document.text(near: 1)
            let list = contents.prefix(80).joined(separator: "\n")
            // Real text, not the title page, and the list of contents only when the file has none of its own.
            let texts = read.pages.prefix(60).filter { $0.text.count > 600 && (list.isEmpty || !PageCleaner.isList($0.text)) }
            let opening = Array((texts.isEmpty ? read.pages : texts).prefix(6))
            return (list.isEmpty ? opening : [PageText(page: 0, text: "Contents:\n\(list)")] + opening, nil)
        }
    }

    // MARK: - Writing

    private func write(_ pages: [PageText], _ scope: SummaryScope, _ budget: TokenBudget, _ fingerprint: String, _ report: AskReport) async throws -> String {
        let final = ModelRequest(instructions: "You summarize documents. " + Self.style, prompt: "", longestReply: Self.longestReply)
        let room = await budget.room(besides: final)
        var texts = pages.map(\.text)

        if case .overview = scope {
            // One look at the beginning, not a reading of everything.
            texts = await budget.pack(texts, to: room)
        }
        // Notes on the parts, then notes on the notes, until all of it fits in one request.
        for _ in 0 ..< 12 {
            let parts = try await parts(of: texts, room: room, budget)
            if parts.count <= 1 { return try await finish(parts.first ?? "", final, budget, report) }

            texts = []
            for (number, part) in parts.enumerated() {
                try Task.checkCancellation()
                await report(.progress(AppStrings.AI.summarizingPart(number + 1, of: parts.count)))
                texts.append(try await notes(on: part, budget, fingerprint))
            }
        }
        throw AIError.tooLong
    }

    /// Joins pages into parts that are as large as the model can read.
    private func parts(of texts: [String], room: Int, _ budget: TokenBudget) async throws -> [String] {
        guard room > 200 else { throw AIError.tooLong }
        var parts: [String] = []
        var part = "", used = 0
        for text in texts {
            for piece in await budget.split(text, into: room) {
                try Task.checkCancellation()
                let count = await budget.count(piece) + 2
                if used + count > room, !part.isEmpty {
                    parts.append(part)
                    (part, used) = ("", 0)
                }
                part += part.isEmpty ? piece : "\n\n" + piece
                used += count
            }
        }
        if !part.isEmpty { parts.append(part) }
        return parts
    }

    private func notes(on part: String, _ budget: TokenBudget, _ fingerprint: String) async throws -> String {
        var all = saved(fingerprint)
        let key = Self.key(of: part)
        if let done = all.parts[key] { return done }

        let request = ModelRequest(instructions: Self.partInstructions, prompt: part, longestReply: Self.longestNotes)
        let notes: String
        do {
            notes = ModelText.tidy(try await budget.client.fullText(request))
        } catch AIError.refused {
            // One passage the model won't touch shouldn't cost the whole summary.
            notes = ""
        }
        all.parts[key] = notes
        files.save(all, for: document.documentID)
        return notes
    }

    private static func key(of text: String) -> String {
        // The same on every launch, unlike Swift's own hash.
        String(text.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }, radix: 36)
    }

    private func finish(_ text: String, _ request: ModelRequest, _ budget: TokenBudget, _ report: AskReport) async throws -> String {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AIError.refused }
        await report(.progress(AppStrings.AI.generating))
        var request = request
        request.prompt = text
        var summary = ""
        for try await part in budget.client.text(request) {
            summary = ModelText.tidy(part)
            await report(.text(summary))
        }
        try Task.checkCancellation()
        guard !summary.isEmpty else { throw AIError.failed }
        return summary
    }
}
