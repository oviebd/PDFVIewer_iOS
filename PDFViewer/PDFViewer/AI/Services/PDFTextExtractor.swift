//
//  PDFTextExtractor.swift
//  PDFViewer
//

import Foundation
import PDFKit

protocol PDFTextExtractorProtocol {
    func extractPageText(from url: URL, pageNumber: Int) throws -> String
    func extractAllText(from url: URL) throws -> String
    func extractNearbyContext(from url: URL, pageNumber: Int, maxCharacters: Int) throws -> String
}

struct PDFTextExtractor: PDFTextExtractorProtocol {
    func extractPageText(from url: URL, pageNumber: Int) throws -> String {
        guard let document = PDFDocument(url: url) else {
            throw AIServiceError.generationFailed
        }
        let index = pageNumber - 1
        guard index >= 0, index < document.pageCount, let page = document.page(at: index) else {
            return ""
        }
        return page.string ?? ""
    }

    func extractAllText(from url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else {
            throw AIServiceError.generationFailed
        }
        var parts: [String] = []
        for index in 0..<document.pageCount {
            if let page = document.page(at: index), let text = page.string, !text.isEmpty {
                parts.append(text)
            }
        }
        return parts.joined(separator: "\n\n")
    }

    func extractNearbyContext(from url: URL, pageNumber: Int, maxCharacters: Int = 1200) throws -> String {
        let text = try extractPageText(from: url, pageNumber: pageNumber)
        if text.count <= maxCharacters {
            return text
        }
        return String(text.prefix(maxCharacters))
    }
}
