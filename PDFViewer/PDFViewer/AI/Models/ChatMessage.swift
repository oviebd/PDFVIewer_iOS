//
//  ChatMessage.swift
//  PDFViewer
//

import Foundation

struct ChatMessage: Identifiable, Equatable {
    enum Role: Equatable {
        case user
        case assistant
    }

    let id: UUID
    let role: Role
    let text: String
    let sourcePages: [Int]

    init(id: UUID = UUID(), role: Role, text: String, sourcePages: [Int] = []) {
        self.id = id
        self.role = role
        self.text = text
        self.sourcePages = sourcePages
    }
}

struct AIAnswer: Equatable {
    let text: String
    let sourcePages: [Int]
}

struct AISummaryResult: Equatable {
    let overview: String
    let keyPoints: [String]
    let sourcePages: [Int]
}

struct AISearchResult: Identifiable, Equatable {
    let id: UUID
    let title: String
    let snippet: String
    let pageNumber: Int
    let highlightText: String?
    /// Which of the matches on the page this is, counted from 0.
    let occurrence: Int

    init(
        id: UUID = UUID(),
        title: String,
        snippet: String,
        pageNumber: Int,
        highlightText: String? = nil,
        occurrence: Int = 0
    ) {
        self.id = id
        self.title = title
        self.snippet = snippet
        self.pageNumber = pageNumber
        self.highlightText = highlightText
        self.occurrence = occurrence
    }
}

enum SummarizeScope: Equatable {
    case selection(String)
    case page(Int)
    case document
}

enum SearchMode: Equatable {
    case exact
    case smart
}
