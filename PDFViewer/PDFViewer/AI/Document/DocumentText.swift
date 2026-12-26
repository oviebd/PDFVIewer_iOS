//
//  DocumentText.swift
//  PDFViewer
//
//  Reads the text of one open document in the background: first the text that is in the
//  file, then the scanned pages, starting at the page on screen. What it has read is
//  saved, so the next time it goes on where it stopped.
//

import Foundation
import PDFKit

struct PageText: Codable, Equatable, Sendable {
    let page: Int
    let text: String
    /// Recognized in a scan. The PDF itself doesn't have this text.
    var isRecognized = false
}

struct ReadingProgress: Equatable, Sendable {
    enum Stage: Equatable, Sendable {
        case notStarted
        /// Taking the text out of the file.
        case reading
        case recognizing
        /// Waits with scanned pages until the device has cooled down or left Low Power Mode.
        case paused
        case finished
        case failed
    }

    var stage: Stage
    var done = 0
    var total = 0
}

/// Everything read so far.
struct ReadText: Equatable, Sendable {
    /// In page order. Pages without text are left out.
    var pages: [PageText] = []
    var pageCount = 0
    /// Scanned pages that haven't been read yet.
    var waiting = 0

    var characters: Int { pages.reduce(0) { $0 + $1.text.count } }
}

/// What the services need from a document.
protocol DocumentTextProviding: AnyObject, Sendable {
    var documentID: String { get }
    func fingerprint() async -> String
    func progress() async -> ReadingProgress
    /// Waits until there is text to work with. In a scan that is a few pages around `page`.
    func text(near page: Int) async throws -> ReadText
    /// Reads these pages first when they haven't been read yet.
    func text(ofPages pages: ClosedRange<Int>) async throws -> [PageText]
    func passages(for question: String, after previous: String?, limit: Int) async -> [Passage]
    /// Text recognized in scans, by page. The PDF itself doesn't have it.
    func recognizedPages() async -> [Int: String]
}

actor DocumentText: DocumentTextProviding {
    nonisolated let documentID: String
    private let url: URL?
    private let files: DocumentFiles
    private let recognizer: any TextRecognizing
    private let shouldRest: @Sendable () -> Bool

    private var document: PDFDocument?
    private var savedFingerprint: String?
    private var pageCount = 0
    private var pages: [Int: PageText] = [:]
    private var waiting: Set<Int> = []
    /// Pages someone is waiting for right now.
    private var wanted: Set<Int> = []
    private var currentPage = 1
    private var hasFileText = false
    private var state = ReadingProgress(stage: .notStarted)
    private var work: Task<Void, Never>?
    private var index = PassageIndex()
    private var indexed: Set<Int> = []

    /// Pages read around the current one before a question about a scan is answered.
    static let nearbyPages = 6

    init(documentID: String, url: URL?, files: DocumentFiles = .shared, recognizer: any TextRecognizing = VisionTextRecognizer(),
         shouldRest: @escaping @Sendable () -> Bool = DocumentText.isDeviceStrained) {
        self.documentID = documentID
        self.url = url
        self.files = files
        self.recognizer = recognizer
        self.shouldRest = shouldRest
    }

    static let isDeviceStrained: @Sendable () -> Bool = {
        let info = ProcessInfo.processInfo
        return info.isLowPowerModeEnabled || info.thermalState == .serious || info.thermalState == .critical
    }

    // MARK: - Starting and stopping

    func start(at page: Int) {
        currentPage = page
        guard work == nil, state.stage != .finished, state.stage != .failed else { return }
        work = Task(priority: .utility) { [weak self] in await self?.read() }
    }

    func moved(to page: Int) { currentPage = page }

    func stop() {
        guard let work else { return }
        work.cancel()
        self.work = nil
        save()
    }

    // MARK: - What has been read

    func progress() -> ReadingProgress { state }

    func fingerprint() -> String {
        if savedFingerprint == nil { savedFingerprint = url.flatMap(DocumentFiles.fingerprint) }
        return savedFingerprint ?? ""
    }

    func text(near page: Int) async throws -> ReadText {
        try await waitForFileText()
        // Enough of the document can already be read without the scanned pages.
        if isMostlyScanned {
            let first = max(1, min(page, pageCount) - 1)
            try await wait(for: waiting.intersection(first ..< first + Self.nearbyPages))
            // Picture pages, or a script that can't be recognized. A few more pages will tell.
            if isHardlyReadable { try await wait(for: Set(waiting.sorted().prefix(Self.nearbyPages))) }
            // The advertisement on its cover would stand for the whole book.
            if isHardlyReadable { throw readPages.isEmpty && waiting.isEmpty ? emptyReason() : AIError.unreadableScan }
        }
        let read = ReadText(pages: readPages, pageCount: pageCount, waiting: waiting.count)
        if read.pages.isEmpty { throw waiting.isEmpty ? emptyReason() : AIError.unreadableScan }
        return read
    }

    func text(ofPages range: ClosedRange<Int>) async throws -> [PageText] {
        try await waitForFileText()
        try await wait(for: waiting.intersection(range))
        return range.compactMap { pages[$0] }.filter { !$0.text.isEmpty }
    }

    func passages(for question: String, after previous: String?, limit: Int) async -> [Passage] {
        for page in pages.keys.sorted() where !indexed.contains(page) {
            guard let text = pages[page]?.text else { continue }
            indexed.insert(page)
            index.add(page: page, text: text)
            if indexed.count.isMultiple(of: 50) { await Task.yield() }
        }
        return index.best(for: question, after: previous, limit: limit)
    }

    func recognizedPages() -> [Int: String] { pages.filter(\.value.isRecognized).mapValues(\.text) }

    /// Pages without text that isn't waiting to be recognized: it was tried in vain.
    private var emptyPages: Int { pages.values.count { $0.text.isEmpty && !waiting.contains($0.page) } }

    private var isMostlyScanned: Bool {
        (waiting.count + emptyPages + pages.values.count(where: \.isRecognized)) * 2 > pageCount
    }

    /// Whether fewer than a quarter of the pages tried so far gave more than a few words.
    private var isHardlyReadable: Bool {
        let good = pages.values.count { !waiting.contains($0.page) && PageCleaner.letters(in: $0.text) >= 40 }
        return good * 4 < good + emptyPages || good + emptyPages == 0
    }

    private var readPages: [PageText] { pages.values.filter { !$0.text.isEmpty }.sorted { $0.page < $1.page } }

    private func waitForFileText() async throws {
        while !hasFileText {
            if state.stage == .failed { throw AIError.cannotOpen }
            start(at: currentPage)
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private func wait(for needed: Set<Int>) async throws {
        defer { wanted.subtract(needed) }
        while !waiting.isDisjoint(with: needed) {
            wanted.formUnion(needed)
            if work == nil {
                // Recognizing gave up, or the document was closed.
                guard state.stage != .failed else { return }
                start(at: currentPage)
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    /// Nothing was found: a scan in a script that can't be recognized, or blank pages.
    private func emptyReason() -> AIError {
        guard let page = openDocument()?.page(at: 0) else { return .cannotOpen }
        return page.hasPicture ? .unreadableScan : .noText
    }

    // MARK: - Reading

    private func openDocument() -> PDFDocument? {
        if document == nil { document = url.flatMap(PDFDocument.init) }
        return document
    }

    private func read() async {
        if !hasFileText { await readFileText() }
        if hasFileText, !Task.isCancelled { await recognizeScans() }
        if !Task.isCancelled { work = nil }
    }

    private func readFileText() async {
        let fingerprint = fingerprint()
        if let saved = files.text(for: documentID), saved.fingerprint == fingerprint {
            pageCount = saved.pageCount
            pages = Dictionary(saved.pages.map { ($0.page, $0) }, uniquingKeysWith: { first, _ in first })
            waiting = saved.waiting
            hasFileText = true
            return
        }
        guard let document = openDocument(), !document.isLocked, document.pageCount > 0 else {
            state = ReadingProgress(stage: .failed)
            return
        }

        let count = document.pageCount
        var texts: [String] = []
        texts.reserveCapacity(count)
        for number in 0 ..< count {
            texts.append(autoreleasepool { document.page(at: number)?.string?.withoutControlCharacters ?? "" })
            state = ReadingProgress(stage: .reading, done: number + 1, total: count)
            if number.isMultiple(of: 10) {
                await Task.yield()
                if Task.isCancelled { return }
            }
        }

        let cleaner = PageCleaner(pages: texts)
        for (number, text) in texts.enumerated() {
            let letters = cleaner.ownLetters(in: text)
            let isScan = PageCleaner.letters(in: text) == 0 || (letters < 200 && document.page(at: number)?.hasPicture == true)
            if isScan { waiting.insert(number + 1) }
            pages[number + 1] = PageText(page: number + 1, text: cleaner.clean(text))
        }
        // In a scanned book, the few words the file does have are a website's name, not the page's text.
        if waiting.count * 2 > count {
            for page in waiting { pages[page] = PageText(page: page, text: "") }
        }
        pageCount = count
        hasFileText = true
        save()
    }

    private func recognizeScans() async {
        let total = waiting.count
        var failures = 0
        while let page = nextPage() {
            if wanted.isDisjoint(with: waiting), shouldRest() {
                state = ReadingProgress(stage: .paused, done: pageCount - waiting.count, total: pageCount)
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                continue
            }
            state = ReadingProgress(stage: .recognizing, done: pageCount - waiting.count, total: pageCount)
            guard let image = autoreleasepool(invoking: { openDocument()?.page(at: page - 1)?.imageForReading() }) else {
                waiting.remove(page)
                continue
            }
            do {
                let text = try await recognizer.text(in: image)
                if Task.isCancelled { return }
                finish(page, with: text)
                failures = 0
                if (total - waiting.count).isMultiple(of: 10) { save() }
            } catch {
                if Task.isCancelled { return }
                failures += 1
                // Leaves the rest for the next time the document is opened.
                if failures == 3 {
                    state = ReadingProgress(stage: .failed)
                    save()
                    return
                }
            }
        }
        state = ReadingProgress(stage: .finished, done: pageCount, total: pageCount)
        if total > 0 { save() }
    }

    /// First what someone is waiting for, then from the current page to the end, then the pages before it.
    private func nextPage() -> Int? {
        waiting.intersection(wanted).min() ?? waiting.filter { $0 >= currentPage }.min() ?? waiting.max()
    }

    private func finish(_ page: Int, with recognized: String) {
        waiting.remove(page)
        let own = pages[page]?.text ?? ""
        guard PageCleaner.letters(in: recognized) > PageCleaner.letters(in: own) * 3 / 2 else { return }
        pages[page] = PageText(page: page, text: recognized, isRecognized: true)
        // Its few words from the file may already have been indexed. The recognized text says more.
        if !own.isEmpty, indexed.contains(page) { index = PassageIndex(); indexed = [] } else { indexed.remove(page) }
    }

    private func save() {
        guard hasFileText else { return }
        files.save(SavedText(fingerprint: fingerprint(), pageCount: pageCount, pages: pages.values.sorted { $0.page < $1.page }, waiting: waiting),
                   for: documentID)
    }
}
