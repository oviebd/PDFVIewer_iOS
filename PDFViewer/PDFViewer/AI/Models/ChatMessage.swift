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
    var text: String
    /// Pages the answer came from.
    var sourcePages: [Int]
    /// Something to know about the answer, for example that only part of a scan was read.
    var note: String?
    var place: ModelPlace

    init(id: UUID = UUID(), role: Role, text: String, sourcePages: [Int] = [], note: String? = nil, place: ModelPlace = .device) {
        self.id = id
        self.role = role
        self.text = text
        self.sourcePages = sourcePages
        self.note = note
        self.place = place
    }
}

/// What a service says while it is working.
enum AskUpdate: Equatable, Sendable {
    case progress(String)
    /// Everything written so far.
    case text(String)
}

typealias AskReport = @MainActor @Sendable (AskUpdate) -> Void

struct AIAnswer: Equatable, Sendable {
    var text: String
    var sourcePages: [Int] = []
    var note: String?
    var place = ModelPlace.device
}

struct AISearchResult: Identifiable, Equatable, Sendable {
    /// The same match keeps its identity when a search is repeated.
    var id: String { "\(pageNumber)-\(highlightText ?? snippet)-\(occurrence)" }
    let snippet: String
    let pageNumber: Int
    /// The words to mark on the page, exactly as they are in the file.
    let highlightText: String?
    /// Which of the matches on the page this is, counted from 0.
    let occurrence: Int

    init(snippet: String, pageNumber: Int, highlightText: String? = nil, occurrence: Int = 0) {
        self.snippet = snippet
        self.pageNumber = pageNumber
        self.highlightText = highlightText
        self.occurrence = occurrence
    }
}
