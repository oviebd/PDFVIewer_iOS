//
//  ContextBuilder.swift
//  PDFViewer
//

import Foundation

enum ContextBuilder {
    static func buildContext(from chunks: [DocumentChunk], maxCharacters: Int = 6000) -> String {
        var result = ""
        for chunk in chunks {
            let header = "[Page \(chunk.pageNumber)]"
            let entry = "\(header)\n\(chunk.text)\n\n"
            if result.count + entry.count > maxCharacters { break }
            result += entry
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func buildConversationHistory(from messages: [ChatMessage], maxTurns: Int) -> String {
        let recent = messages.suffix(maxTurns * 2)
        guard !recent.isEmpty else { return "" }

        var history = "Previous conversation:\n"
        for message in recent {
            switch message.role {
            case .user:
                history += "User: \(message.text)\n"
            case .assistant:
                history += "Assistant: \(message.text)\n"
            }
        }
        return history
    }
}
