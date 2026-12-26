//
//  PageCleaner.swift
//  PDFViewer
//

import Foundation

/// Tells a page's own text from what is printed on every page: headers, page numbers and watermarks.
struct PageCleaner {
    /// Lines found on many pages, with the digits left out so that "Page 7" and "Page 8" are the same.
    private let repeated: Set<String>

    init(pages: [String]) {
        var pagesWithLine: [String: Int] = [:]
        var written = 0
        for page in pages {
            let lines = Set(page.split(whereSeparator: \.isNewline).map(Self.key))
            if !lines.isEmpty { written += 1 }
            for line in lines { pagesWithLine[line, default: 0] += 1 }
        }
        let many = max(4, Int((Double(written) * 0.3).rounded(.up)))
        repeated = Set(pagesWithLine.filter { $0.value >= many }.keys)
    }

    private static func key(_ line: Substring) -> String {
        line.lowercased().filter { !$0.isNumber && !$0.isWhitespace }
    }

    /// Removes repeated lines from the top and the bottom. In the middle they may belong to the text.
    func clean(_ page: String) -> String {
        var lines = page.split(whereSeparator: \.isNewline)[...]
        for _ in 0 ..< 4 {
            if let first = lines.first, repeated.contains(Self.key(first)) { lines.removeFirst() }
            if let last = lines.last, repeated.contains(Self.key(last)) { lines.removeLast() }
        }
        let cleaned = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        // Pages that are nearly all the same, like forms, are not made of headers.
        return Self.letters(in: cleaned) * 2 < Self.letters(in: page) ? page.trimmingCharacters(in: .whitespacesAndNewlines) : cleaned
    }

    /// Letters that belong to this page only.
    func ownLetters(in page: String) -> Int {
        page.split(whereSeparator: \.isNewline)
            .filter { !repeated.contains(Self.key($0)) }
            .reduce(0) { $0 + Self.letters(in: $1) }
    }

    static func letters(in text: some StringProtocol) -> Int { text.count { $0.isLetter || $0.isNumber } }

    /// Whether a page is a table of contents or an index: lines that end in a page number.
    static func isList(_ page: String) -> Bool {
        let lines = page.split(whereSeparator: \.isNewline)
        return lines.count { $0.last?.isNumber == true } * 3 > lines.count
    }
}

extension String {
    /// Some PDFs have invisible zero characters in their text. A model stops reading at the first one.
    var withoutControlCharacters: String {
        let isControl = { (byte: UInt8) in (byte < 32 && byte != 9 && byte != 10 && byte != 13) || byte == 127 }
        guard utf8.contains(where: isControl) else { return self }
        return String(decoding: utf8.filter { !isControl($0) }, as: UTF8.self)
    }
}
