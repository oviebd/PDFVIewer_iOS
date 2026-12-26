//
//  ExplainService.swift
//  PDFViewer
//

import Foundation

/// Explains selected text, or a whole page, in simpler words.
struct ExplainService {
    let document: any DocumentTextProviding
    var models = ModelChooser.live

    private static let instructions = """
    You explain text from a document in simple words to someone who is reading it. Be accurate and brief: \
    at most two short paragraphs, without headings. Don't add facts that are not in the text. Answer in the language of the text.
    """

    private static let longestReply = 500

    func explain(_ selection: String, page: Int, report: AskReport) async throws -> AIAnswer {
        let selection = selection.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !selection.isEmpty else { throw AIError.noText }
        // The page only helps to understand the selection, so it isn't worth failing over.
        let around = await (try? document.text(ofPages: page ... page).first?.text) ?? ""
        try Task.checkCancellation()
        return try await run(selection, around: around, page: page, report)
    }

    func explainPage(_ page: Int, report: AskReport) async throws -> AIAnswer {
        await report(.progress(AppStrings.AI.preparing))
        guard let text = try await document.text(ofPages: page ... page).first?.text else { throw AIError.noText }
        return try await run(text, around: "", page: page, report)
    }

    private func run(_ text: String, around page: String, page number: Int, _ report: AskReport) async throws -> AIAnswer {
        await report(.progress(AppStrings.AI.generating))
        return try await models.run { client in
            try await LanguageCheck.check(text, with: client)
            return try await TokenBudget.fitting(client) { budget in
                var request = ModelRequest(instructions: Self.instructions, prompt: Self.prompt("", around: page.isEmpty ? "" : " "), longestReply: Self.longestReply)
                let room = await budget.room(besides: request)
                let text = await budget.trim(text, to: room)
                let left = await min(room - budget.count(text), 500)
                request.prompt = Self.prompt(text, around: await budget.trim(Self.surroundings(of: text, in: page), to: left))

                var answer = ""
                for try await part in client.text(request) {
                    answer = ModelText.tidy(part)
                    await report(.text(answer))
                }
                try Task.checkCancellation()
                guard !answer.isEmpty else { throw AIError.failed }
                return AIAnswer(text: answer, sourcePages: [number], place: client.place)
            }
        }
    }

    /// The part of the page around the selection, starting a little before it.
    static func surroundings(of selection: String, in page: String) -> String {
        guard let found = page.range(of: selection.prefix(40)) else { return page }
        let start = page.index(found.lowerBound, offsetBy: -600, limitedBy: page.startIndex) ?? page.startIndex
        return String(page[start...])
    }

    private static func prompt(_ text: String, around page: String) -> String {
        let explain = "Explain this text:\n\n\(text)"
        return page.isEmpty ? explain : "The page it is on, for context only:\n\n\(page)\n\n\(explain)"
    }
}
