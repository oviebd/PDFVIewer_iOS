//
//  PassageIndex.swift
//  PDFViewer
//
//  Finds the passages that fit a question best. Rare words count more than common
//  ones, and words like "what" and "the" don't count at all.
//

import Foundation

struct Passage: Equatable, Sendable {
    let page: Int
    let text: String
}

struct PassageIndex: Sendable {
    static let passageLength = 1000

    private(set) var passages: [Passage] = []
    private var wordCounts: [[String: Int]] = []
    private var lengths: [Int] = []
    private var passagesWithWord: [String: Int] = [:]
    private var totalLength = 0

    mutating func add(page: Int, text: String) {
        for piece in Self.pieces(of: text) {
            let words = Self.words(in: piece)
            guard !words.isEmpty else { continue }
            let counts = Dictionary(words.map { ($0, 1) }, uniquingKeysWith: +)
            passages.append(Passage(page: page, text: piece))
            wordCounts.append(counts)
            lengths.append(words.count)
            totalLength += words.count
            for word in counts.keys { passagesWithWord[word, default: 0] += 1 }
        }
    }

    /// The best passages, best first. Words of the question before this one count a little,
    /// so "and how much does that cost?" still finds something.
    func best(for question: String, after previous: String? = nil, limit: Int) -> [Passage] {
        ranked(question, previous).prefix(limit).map { passages[$0] }
    }

    private func ranked(_ question: String, _ previous: String?) -> [Int] {
        guard !passages.isEmpty else { return [] }
        var weights = Dictionary(Self.words(in: question).map { ($0, 1.0) }, uniquingKeysWith: { first, _ in first })
        for word in previous.map(Self.words) ?? [] where weights[word] == nil { weights[word] = 0.3 }

        let count = Double(passages.count)
        let average = Double(totalLength) / count
        let rarity = weights.reduce(into: [String: Double]()) { result, word in
            guard let found = passagesWithWord[word.key].map(Double.init) else { return }
            result[word.key] = word.value * log(1 + (count - found + 0.5) / (found + 0.5))
        }
        guard !rarity.isEmpty else { return [] }

        var scores: [(index: Int, score: Double)] = []
        for (index, counts) in wordCounts.enumerated() {
            let size = 1.2 * (0.25 + 0.75 * Double(lengths[index]) / average)
            let score = rarity.reduce(0.0) { total, word in
                guard let times = counts[word.key].map(Double.init) else { return total }
                return total + word.value * times * 2.2 / (times + size)
            }
            if score > 0 { scores.append((index, score)) }
        }
        return scores.sorted { $0.score == $1.score ? $0.index < $1.index : $0.score > $1.score }.map(\.index)
    }

    // MARK: - Text

    /// Pieces of about the same length that start and end at a line or a word, and share a line or so.
    static func pieces(of text: String) -> [String] {
        var pieces: [String] = []
        var rest = Substring(text)
        while true {
            guard rest.count > passageLength * 5 / 4 else {
                let last = rest.trimmingCharacters(in: .whitespacesAndNewlines)
                if !last.isEmpty { pieces.append(last) }
                return pieces
            }
            let end = rest.index(rest.startIndex, offsetBy: passageLength)
            let half = rest.index(rest.startIndex, offsetBy: passageLength / 2)
            let cut = rest[half ..< end].lastIndex(where: \.isNewline) ?? rest[half ..< end].lastIndex(where: \.isWhitespace) ?? end
            pieces.append(rest[..<cut].trimmingCharacters(in: .whitespacesAndNewlines))

            let overlap = rest.index(cut, offsetBy: -120)
            let start = rest[overlap ..< cut].firstIndex(where: \.isNewline) ?? rest[overlap ..< cut].firstIndex(where: \.isWhitespace) ?? cut
            rest = rest[start...].drop(while: \.isWhitespace)
        }
    }

    /// Words in lower case, without endings. Languages that don't put spaces between words give pairs of characters.
    static func words(in text: String) -> [String] {
        var words: [String] = []
        for run in text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            if run.unicodeScalars.contains(where: isUnspaced) {
                let characters = Array(run)
                if characters.count == 1 { words.append(String(run)) }
                for index in characters.indices.dropLast() { words.append(String(characters[index ... index + 1])) }
            } else {
                let word = run.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                guard word.count > 1 || word.first?.isNumber == true, !stopWords.contains(word) else { continue }
                words.append(stem(word))
            }
        }
        return words
    }

    /// "connections" and "connecting" become "connect". Rough, but the same on both sides.
    private static func stem(_ word: String) -> String {
        guard word.count > 4, word.utf8.allSatisfy({ $0 < 0x80 }) else { return word }
        if word.hasSuffix("ies") { return word.dropLast(3) + "y" }
        for ending in ["ing", "ed", "es", "s"] where word.hasSuffix(ending) && !word.hasSuffix("ss") && word.count - ending.count >= 3 {
            var stem = String(word.dropLast(ending.count))
            if stem.hasSuffix("e") { stem.removeLast() }
            return stem
        }
        return word.hasSuffix("e") ? String(word.dropLast()) : word
    }

    private static func isUnspaced(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0E00 ... 0x0EFF, 0x1000 ... 0x109F, 0x1780 ... 0x17FF, // Thai, Lao, Burmese, Khmer
             0x3040 ... 0x30FF, 0x3400 ... 0x9FFF, 0xAC00 ... 0xD7AF, 0xF900 ... 0xFAFF, 0x20000 ... 0x3FFFF: true
        default: false
        }
    }

    private static let stopWords = Set("""
    a about after all also am an and any are as at be been before but by can could did do does doing for from give had has have he her \
    here him his how i if in into is it its just like make many me more most much my no not of on one or our out over please say set she \
    should so some something tell than that the their them then there these they this those to too under up us use used using very was we \
    were what when where which while who whom whose why will with would you your document pdf page
    """.split(separator: " ").map(String.init))
}
