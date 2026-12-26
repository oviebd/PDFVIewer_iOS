//
//  AITestSupport.swift
//  PDFViewerTests
//
//  A model that answers from a script, a recognizer without Vision, and PDFs made on the spot.
//

import os
import PDFKit
import UIKit
@testable import PDFViewer
import XCTest

final class FakeModel: LanguageModelClient, @unchecked Sendable {
    let place: ModelPlace
    var currentStatus = AIAvailabilityStatus.available
    var context = 4096
    /// Off, like iOS before 26.4.
    var canCount = true
    var tokensPerCharacter = 0.25
    var languages: Set<String> = ["en", "zh", "ja"]
    var delay: Duration = .zero
    var reply: (ModelRequest) throws -> String = { _ in "An answer." }

    private let log = OSAllocatedUnfairLock(initialState: [ModelRequest]())
    var requests: [ModelRequest] { log.withLock { $0 } }

    init(place: ModelPlace = .device) { self.place = place }

    func tokens(_ text: String) -> Int { Int((Double(text.count) * tokensPerCharacter).rounded(.up)) }

    func status() -> AIAvailabilityStatus { currentStatus }
    func contextSize() async -> Int { context }
    func tokenCount(_ text: String) async -> Int? { canCount ? tokens(text) : nil }
    func supports(_ language: Locale.Language) async -> Bool { languages.contains(language.languageCode?.identifier ?? "") }

    /// Like the real one, it fails when everything together is too long.
    func text(_ request: ModelRequest) -> AsyncThrowingStream<String, Error> {
        log.withLock { $0.append(request) }
        return AsyncThrowingStream { continuation in
            let task = Task { [self] in
                do {
                    if tokens(request.instructions) + tokens(request.prompt) + request.longestReply > context { throw AIError.tooLong }
                    let reply = try reply(request)
                    for length in [reply.count / 2, reply.count] {
                        continuation.yield(String(reply.prefix(length)))
                        try await Task.sleep(for: delay)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension ModelChooser {
    static func fake(_ model: FakeModel, cloud: FakeModel? = nil) -> ModelChooser {
        ModelChooser(device: model, cloud: cloud, wantsCloud: { cloud != nil })
    }
}

/// "Reads" a scan by looking at the brightness of its first corner, where `TestPDF.scan` hides the page number.
final class FakeRecognizer: TextRecognizing, @unchecked Sendable {
    var delay: Duration = .zero
    var fails = false
    var text: (Int) -> String = { "Recognized words of page \($0) about the harbour and its boats." }
    private let log = OSAllocatedUnfairLock(initialState: [Int]())
    var pagesRead: [Int] { log.withLock { $0 } }

    func text(in image: CGImage) async throws -> String {
        try await Task.sleep(for: delay)
        if fails { throw CocoaError(.featureUnsupported) }
        let page = Self.hiddenNumber(in: image)
        log.withLock { $0.append(page) }
        return text(page)
    }

    private static func hiddenNumber(in image: CGImage) -> Int {
        var pixel: [UInt8] = [0, 0, 0, 0]
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        // The middle of the page.
        context.draw(image, in: CGRect(x: -image.width / 2, y: -image.height / 2, width: image.width, height: image.height))
        return Int((Double(pixel[0]) / 5).rounded())
    }
}

enum TestPDF {
    static let size = CGSize(width: 612, height: 792)

    /// Pages with real text.
    static func text(_ pages: [String], header: String? = nil) throws -> URL {
        try write(pages.count) { index, _ in
            if let header { draw("\(header) \(index + 1)", at: 30) }
            draw(pages[index], at: 60)
        }
    }

    /// Pages that are pictures. The middle of each has a shade that tells which page it is.
    static func scan(pages: Int, watermark: String? = nil, every: Int = 1) throws -> URL {
        try write(pages) { index, _ in
            let shade = CGFloat((index + 1) * 5) / 255
            let image = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 1000), format: .one).image { context in
                UIColor(red: shade, green: shade, blue: shade, alpha: 1).setFill()
                context.fill(CGRect(x: 0, y: 0, width: 800, height: 1000))
            }
            image.draw(in: CGRect(origin: .zero, size: size))
            if let watermark, index.isMultiple(of: every) { draw(watermark, at: 760) }
        }
    }

    private static func draw(_ text: String, at y: CGFloat) {
        (text as NSString).draw(in: CGRect(x: 40, y: y, width: 530, height: 700), withAttributes: [.font: UIFont.systemFont(ofSize: 11)])
    }

    private static func write(_ pages: Int, _ draw: (Int, CGContext) -> Void) throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).writePDF(to: url) { context in
            for index in 0 ..< pages {
                context.beginPage()
                draw(index, context.cgContext)
            }
        }
        return url
    }
}

private extension UIGraphicsImageRendererFormat {
    static var one: UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return format
    }
}

extension DocumentFiles {
    static func temporary() -> DocumentFiles { DocumentFiles(directory: URL.temporaryDirectory.appending(path: "AI-\(UUID().uuidString)")) }
}

/// A document that has already been read.
final class FakeDocument: DocumentTextProviding, @unchecked Sendable {
    let documentID: String
    let pages: [PageText]
    var waiting = 0
    var error: AIError?
    private var index = PassageIndex()

    init(_ pages: [String], id: String = UUID().uuidString) {
        documentID = id
        self.pages = pages.enumerated().map { PageText(page: $0 + 1, text: $1) }
        for page in self.pages { index.add(page: page.page, text: page.text) }
    }

    func fingerprint() async -> String { "one" }
    func progress() async -> ReadingProgress { ReadingProgress(stage: .finished, done: pages.count, total: pages.count) }
    func text(near page: Int) async throws -> ReadText {
        if let error { throw error }
        return ReadText(pages: pages, pageCount: pages.count + waiting, waiting: waiting)
    }
    func text(ofPages range: ClosedRange<Int>) async throws -> [PageText] { pages.filter { range.contains($0.page) && !$0.text.isEmpty } }
    func passages(for question: String, after previous: String?, limit: Int) async -> [Passage] { index.best(for: question, after: previous, limit: limit) }
    func recognizedPages() async -> [Int: String] { [:] }
}

/// Collects what a service reports.
@MainActor
final class Reports {
    private(set) var all: [AskUpdate] = []
    nonisolated init() {}
    var progress: [String] { all.compactMap { if case .progress(let text) = $0 { text } else { nil } } }
    var texts: [String] { all.compactMap { if case .text(let text) = $0 { text } else { nil } } }
    func add(_ update: AskUpdate) { all.append(update) }
}

func assertThrows(_ expected: AIError, file: StaticString = #filePath, line: UInt = #line, _ work: () async throws -> some Any) async {
    do {
        _ = try await work()
        XCTFail("Should have failed with \(expected)", file: file, line: line)
    } catch {
        XCTAssertEqual(error as? AIError, expected, file: file, line: line)
    }
}
