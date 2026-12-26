//
//  AnswerService.swift
//  PDFViewer
//

import Foundation

/// Answers a question from the passages of the document that fit it best.
struct AnswerService {
    let document: any DocumentTextProviding
    var models = ModelChooser.live

    private static let nothing = "NOT FOUND"
    static let instructions = """
    You answer a reader's questions about a document. Use only the excerpts from the document. Never use outside knowledge \
    and never guess. If no excerpt answers the question, write only \(nothing). Otherwise answer directly in one to four sentences, \
    in the language of the question.
    """

    private static let mostPassages = 8
    private static let longestReply = 500

    func answer(_ question: String, after conversation: [ChatMessage] = [], currentPage: Int, report: AskReport) async throws -> AIAnswer {
        await report(.progress(AppStrings.AI.preparing))
        let read = try await document.text(near: currentPage)
        await report(.progress(AppStrings.AI.retrieving))
        let exchanges = Self.exchanges(in: conversation)
        let passages = await passages(for: question, after: conversation.last { $0.role == .user }?.text, in: read, currentPage: currentPage)

        return try await models.run { client in
            try await LanguageCheck.check(question, with: client)
            try await LanguageCheck.check(passages.prefix(3).map(\.text).joined(separator: "\n"), with: client)
            let answer = try await TokenBudget.fitting(client) { try await ask(question, exchanges, passages, $0, report) }
            return finished(answer ?? AIAnswer(text: AppStrings.AI.notFound, place: client.place), read)
        }
    }

    private func finished(_ answer: AIAnswer, _ read: ReadText) -> AIAnswer {
        var answer = answer
        if read.waiting > 0 { answer.note = AppStrings.AI.partlyRead(read.pageCount - read.waiting, of: read.pageCount) }
        return answer
    }

    /// Nil when these passages don't answer the question.
    private func ask(_ question: String, _ exchanges: [Exchange], _ passages: [Passage], _ budget: TokenBudget, _ report: AskReport) async throws -> AIAnswer? {
        let question = await budget.trim(question, to: 400)
        var request = ModelRequest(instructions: Self.instructions, prompt: Self.prompt(question, exchanges, []), longestReply: Self.longestReply)
        let room = await budget.room(besides: request)
        let fitting = await budget.pack(passages.map { "Excerpt: \($0.text)\n\n" }, to: room).count
        var sent = Array(passages.prefix(fitting))
        if fitting == 1, let only = sent.first { sent = [Passage(page: only.page, text: await budget.trim(only.text, to: room - 10))] }
        request.prompt = Self.prompt(question, exchanges, sent.map(\.text))

        await report(.progress(AppStrings.AI.generating))
        var text = ""
        for try await part in budget.client.text(request) {
            text = ModelText.tidy(part)
            if !Self.saysNothing(text, isFinished: false) { await report(.text(text)) }
        }
        try Task.checkCancellation()
        guard !text.isEmpty, !Self.saysNothing(text, isFinished: true) else { return nil }
        return AIAnswer(text: text, sourcePages: Self.pages(of: text, in: sent), place: budget.client.place)
    }

    /// Whether the model gave up. While it is still writing, "NOT" may become "NOT FOUND".
    static func saysNothing(_ text: String, isFinished: Bool) -> Bool {
        let start = text.prefix(nothing.count).uppercased()
        if start == nothing || (!isFinished && nothing.hasPrefix(start)) { return true }
        // It sometimes says the same in its own words: "The price is not specified", "No discount is mentioned".
        // Not "The club does not provide towels", which is an answer.
        guard text.count < 160 else { return false }
        return text.contains(#/(?i)\b(excerpts?|document|text|passages?)\b.{0,20}\bdo(es)?(n['’]t| not) (contain|provide|say|state|include)/#)
            || text.contains(#/(?i)\bdo(es)?(n['’]t| not) (mention|specify)/#)
            || text.contains(#/(?i)\b(is|are|was|were)(n['’]t| not) (mentioned|specified|stated)/#)
            || text.contains(#/(?i)^no .{1,60} (is|are|was|were) (mentioned|specified|stated)/#)
    }

    // MARK: - Passages

    private func passages(for question: String, after previous: String?, in read: ReadText, currentPage: Int) async -> [Passage] {
        var found: [Passage] = []
        // "What does this page say?" and "Explain the table on page 12" name their page.
        if let page = Self.namedPage(in: question, currentPage: currentPage), let text = read.pages.first(where: { $0.page == page })?.text {
            found = PassageIndex.pieces(of: text).prefix(3).map { Passage(page: page, text: $0) }
        }
        found += await document.passages(for: question, after: previous, limit: Self.mostPassages)
        if found.isEmpty {
            // A question without any words to look for, like "What is this about?"
            let opening = read.pages.prefix(3) + read.pages.filter { $0.page == currentPage }
            found = opening.flatMap { page in PassageIndex.pieces(of: page.text).prefix(2).map { Passage(page: page.page, text: $0) } }
        }
        var seen = Set<String>()
        return Array(found.filter { seen.insert("\($0.page) \($0.text)").inserted }.prefix(Self.mostPassages))
    }

    static func namedPage(in question: String, currentPage: Int) -> Int? {
        if let match = question.firstMatch(of: #/(?i)\bpage\s+(\d{1,5})\b/#) { return Int(match.1) }
        return question.contains(#/(?i)\b(this|current) page\b/#) ? currentPage : nil
    }

    /// The pages whose text the answer is made of. Worked out here, because models make up page numbers.
    static func pages(of answer: String, in passages: [Passage]) -> [Int] {
        let words = Set(PassageIndex.words(in: answer))
        guard !words.isEmpty else { return [] }
        let shared = passages.map { words.intersection(PassageIndex.words(in: $0.text)).count }
        guard let most = shared.max(), most * 2 >= words.count, let best = shared.firstIndex(of: most) else { return [] }
        // A second page only when it says nearly as much of it.
        let second = shared.indices.first { passages[$0].page != passages[best].page && most >= 5 && shared[$0] * 10 >= most * 9 }
        return [best, second].compactMap { $0.map { passages[$0].page } }.sorted()
    }

    // MARK: - Prompt

    struct Exchange: Equatable {
        let question: String
        let answer: String
    }

    /// The last two questions that got an answer, shortened.
    static func exchanges(in conversation: [ChatMessage]) -> [Exchange] {
        zip(conversation, conversation.dropFirst())
            // An earlier "not found" would only invite the next one.
            .filter { $0.role == .user && $1.role == .assistant && $1.text != AppStrings.AI.notFound }
            .suffix(2)
            .map { Exchange(question: shortened($0.text, 200), answer: shortened($1.text, 300)) }
    }

    private static func shortened(_ text: String, _ length: Int) -> String { text.count > length ? text.prefix(length) + "…" : text }

    static func prompt(_ question: String, _ exchanges: [Exchange], _ passages: [String]) -> String {
        var parts: [String] = []
        if !exchanges.isEmpty {
            parts.append("Earlier in the conversation:\n" + exchanges.map { "Reader: \($0.question)\nYou: \($0.answer)" }.joined(separator: "\n"))
        }
        // Not numbered: the model would write the numbers into its answer, and mix them up with those in the text.
        parts.append(passages.map { "Excerpt: \($0)" }.joined(separator: "\n\n"))
        parts.append("Question: \(question)")
        return parts.joined(separator: "\n\n")
    }
}

/// Small repairs to what a model writes.
enum ModelText {
    /// Bold marks and headings would show up as stars and hashes. Lists get real bullets.
    static func tidy(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                // "48 euros [2]." refers to a footnote, which means nothing here. "[22] kilometres" is part of the answer.
                let line = line.replacing(#/ ?\[\d{1,2}\](?=\s*$|[.,;:!?\[])/#, with: "").trimmingCharacters(in: .whitespaces)
                if let mark = line.prefixMatch(of: #/[-*•]\s+/#) { return "• " + line[mark.range.upperBound...] }
                if let mark = line.prefixMatch(of: ##/#+\s+/##) { return String(line[mark.range.upperBound...]) }
                return line
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
