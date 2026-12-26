//
//  TokenBudget.swift
//  PDFViewer
//
//  Models read tokens: about four letters in English, one character in Chinese.
//  Everything sent to a model is measured here first.
//

import Foundation

struct TokenBudget {
    let client: any LanguageModelClient
    /// Below 1 after the model said that a text was too long.
    var share = 1.0

    /// For the wrapping around a prompt, and counting errors.
    private static let overhead = 150

    /// Tokens left for the document's own text.
    func room(besides request: ModelRequest) async -> Int {
        let used = await count(request.instructions) + count(request.prompt) + request.longestReply + Self.overhead
        return max(0, Int(Double(await client.contextSize() - used) * share))
    }

    func count(_ text: String) async -> Int {
        if text.isEmpty { return 0 }
        if let count = await client.tokenCount(text) { return count }
        return Self.estimate(text)
    }

    /// Guesses too high rather than too low.
    static func estimate(_ text: String) -> Int {
        var tokens = 1.0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x41 ... 0x5A, 0x61 ... 0x7A, 0x20: tokens += 0.32
            case 0 ..< 0x80: tokens += 0.75
            case 0x80 ..< 0x0250: tokens += 1
            default: tokens += 1.3
            }
        }
        return Int(tokens.rounded(.up))
    }

    /// The beginning of the text, up to what fits. Ends at a whole word.
    func trim(_ text: String, to room: Int) async -> String {
        guard room > 0 else { return "" }
        var text = text
        while !text.isEmpty {
            let count = await count(text)
            if count <= room { return text }
            let length = min(text.count - 1, Int(Double(text.count) * Double(room) / Double(count) * 0.97))
            var cut = text.prefix(max(0, length))
            if let space = cut.lastIndex(where: \.isWhitespace), cut.distance(from: space, to: cut.endIndex) < 40 { cut = cut[..<space] }
            text = String(cut)
        }
        return ""
    }

    /// As many whole texts as fit, in order. The first one is shortened when even that doesn't fit.
    func pack(_ texts: [String], to room: Int) async -> [String] {
        var packed: [String] = []
        var left = room
        for text in texts {
            let count = await count(text)
            if count > left {
                if packed.isEmpty { packed = [await trim(text, to: room)].filter { !$0.isEmpty } }
                break
            }
            packed.append(text)
            left -= count
        }
        return packed
    }

    /// Cuts a text into pieces that each fit.
    func split(_ text: String, into room: Int) async -> [String] {
        guard room > 0 else { return [] }
        var pieces: [String] = []
        var rest = Substring(text)
        while !rest.isEmpty {
            let piece = await trim(String(rest), to: room)
            guard !piece.isEmpty else { break }
            pieces.append(piece)
            rest = rest.dropFirst(piece.count).drop(while: \.isWhitespace)
        }
        return pieces
    }

    /// Tries once more with much less text when the model still says it was too long.
    static func fitting<Result>(_ client: any LanguageModelClient, _ work: (TokenBudget) async throws -> Result) async throws -> Result {
        do {
            return try await work(TokenBudget(client: client))
        } catch AIError.tooLong {
            return try await work(TokenBudget(client: client, share: 0.35))
        }
    }
}
