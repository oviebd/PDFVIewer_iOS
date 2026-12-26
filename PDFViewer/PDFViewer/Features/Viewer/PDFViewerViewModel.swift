//
//  PDFViewerViewModel.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 28/5/25.
//

import Combine
import PDFKit
import SwiftUI

class PDFViewerViewModel: ObservableObject {
    @Published var pdfData: PDFModelData
    @Published var currentPDF: URL?
    @Published var annotationViewModel: AnnotationViewModel
    @Published var showControls = true
    @Published var actions: PDFKitViewActions
    @Published var settings = PDFSettings(readingMode: .saved, turnsPages: UserDefaults.standard.bool(forKey: PDFViewerViewModel.turnsPagesKey))
    /// 0...100. Dims the page below what the screen itself can do.
    @Published var displayBrightness: CGFloat = UserDefaultsHelper.shared.savedBrightness {
        didSet { UserDefaultsHelper.shared.savedBrightness = displayBrightness }
    }
    @Published private(set) var currentPage = 1
    @Published private(set) var pageCount = 0
    @Published private(set) var outline: [OutlineEntry] = []
    private var knownChapters: (entries: Int, pageCount: Int, chapters: [Chapter])?
    /// The panel over the page on iPhone, or in a popover on iPad.
    @Published var panel: ReaderPanel?
    /// The docked Ask panel on iPad.
    @Published var isAskDocked = false

    private var repository: PDFRepositoryProtocol
    private var cancellables = Set<AnyCancellable>()
    private var backgroundCancellables = Set<AnyCancellable>()
    static let turnsPagesKey = "readerTurnsPages"
    private let pageChangeSubject = PassthroughSubject<Int, Never>()
    /// The document's text for Ask and Search.
    let text: DocumentText

    init(pdfFile: PDFModelData, repository: PDFRepositoryProtocol) {
        let initialActions = PDFKitViewActions()
        let resolvedURL = pdfFile.resolveSecureURL()
        
        self.pdfData = pdfFile
        self.currentPDF = resolvedURL
        self.repository = repository
        self.actions = initialActions
        self.text = DocumentText(documentID: pdfFile.key, url: resolvedURL)
        
        self.annotationViewModel = AnnotationViewModel(currentPDF: resolvedURL, actions: initialActions)
        
        currentPage = max(1, pdfFile.lastOpenedPage)
        pageCount = pdfFile.totalPageCount
        annotationViewModel.onSave = { [weak self] data in
            self?.pdfData.annotationdata = data
            self?.saveToDB()
        }
        initialActions.onTap = { [weak self] in
            self?.showControls.toggle()
        }
        if let url = currentPDF {
            repository.getSingleData(pdfKey: pdfData.key)
                .receive(on: DispatchQueue.main)
                .sink(receiveCompletion: { completion in
                    if case .failure(_) = completion {
                    }
                }, receiveValue: { [weak self] updatedModel in
                    self?.pdfData.annotationdata = updatedModel.annotationdata
                    self?.pdfData.lastOpenedPage = updatedModel.lastOpenedPage
                    self?.pdfData.lastOpenTime = updatedModel.lastOpenTime
                    
                    // Update last opened time NOW that we have synced
                    self?.pdfData.lastOpenTime = Date()
                    self?.saveToDB()
                    
                    self?.actions.loadAnnotations(from: updatedModel.annotationdata, for: url)
                    self?.goToPage()
                })
                .store(in: &cancellables)
        }

        pageChangeSubject
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.saveLastOpenedPageNumberInDb()
            }
            .store(in: &cancellables)
    }
    
    deinit {
        cancellables.removeAll()
        debugPrint("U>> Deinit PdfViewerViewModel")
    }
    
    /// Writes pending strokes now instead of waiting for the autosave delay.
    func saveAnnotations() {
        actions.savePendingChanges()
    }

    func unloadPdfData(){
        saveAnnotations()
        saveLastOpenedPageNumberInDb(isFinal: true)
        Task { [text] in await text.stop() }
        currentPDF?.stopAccessingSecurityScopedResource()
        cancellables.removeAll()
    }
    
    func setReadingMode(_ mode: ReadingMode) {
        UserDefaultsHelper.shared.savedReadingMode = mode.rawValue
        settings.readingMode = mode
        objectWillChange.send()
    }

    func setTurnsPages(_ turnsPages: Bool) {
        UserDefaults.standard.set(turnsPages, forKey: Self.turnsPagesKey)
        settings.turnsPages = turnsPages
        objectWillChange.send()
    }

    private static let zoomStep: CGFloat = 1.25

    func zoomIn() {
        actions.zoom(by: Self.zoomStep)
    }

    func zoomOut() {
        actions.zoom(by: 1 / Self.zoomStep)
    }

    /// Never fully black, or there would be no way back.
    var dimming: Double {
        min(0.8, 1 - displayBrightness / 100)
    }
}

// Db
extension PDFViewerViewModel {
    func updateLastOpenedtime() {
        pdfData.lastOpenTime = Date()
        saveToDB()
    }

    func saveLastOpenedPageNumberInDb(isFinal: Bool = false) {
        if let lastOpenedPageNumber = actions.getCurrentPageNumber() {
            pdfData.lastOpenedPage = lastOpenedPageNumber
            saveToDB(isFinal: isFinal)
        }
    }

    func saveToDB(isFinal: Bool = false) {
        let publisher = repository.update(updatedPdfData: pdfData)
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { completion in
                if case .failure(_) = completion {
                }
            }, receiveValue: { updatedModel in
            })
        
        if isFinal {
            publisher.store(in: &backgroundCancellables)
        } else {
            publisher.store(in: &cancellables)
        }
    }
}

extension PDFViewerViewModel {
   
    func startTrackingProgress() {
        
        actions.onPageChanged = { [weak self] page in
            // PDFKit may report a page in the middle of a view update.
            DispatchQueue.main.async {
                guard let self else { return }
                self.currentPage = page
                self.pageCount = self.actions.getTotalPageNumber() ?? self.pageCount
                self.pageChangeSubject.send(page)
                Task { [text = self.text] in await text.moved(to: page) }
            }
        }
    }

    func goToPage() {
        // 0 when it was never opened. Its first page has to be placed too, or it starts too far down.
        actions.goPage(pageNumber: max(1, pdfData.lastOpenedPage))
    }

    func jumpToPage(_ page: Int) {
        actions.goPage(pageNumber: page)
    }

    /// Reads the table of contents, which can take a moment in a large book.
    func loadOutline() async {
        guard outline.isEmpty, let url = currentPDF else { return }
        outline = await Task.detached(priority: .userInitiated) { OutlineEntry.read(from: url) }.value
    }

    var positionText: String {
        AppStrings.Viewer.position(currentPage, of: max(pageCount, currentPage))
    }

    /// The chapter or section a page belongs to.
    func section(forPage page: Int) -> OutlineEntry? {
        outline.last { $0.page <= page }
    }

    func currentSelectedText() -> String? {
        actions.getSelectedText()
    }

    /// Reads the text in the background. Stops when the document is closed.
    func startReadingText() {
        Task { [text, currentPage] in await text.start(at: currentPage) }
    }

    /// Asked for on every change of the screen, so it is only worked out when something it depends on changed.
    var chapters: [Chapter] {
        if let known = knownChapters, known.entries == outline.count, known.pageCount == pageCount { return known.chapters }
        let chapters = Chapter.list(from: outline, pageCount: pageCount)
        knownChapters = (outline.count, pageCount, chapters)
        return chapters
    }

    func open(_ result: AISearchResult) {
        actions.navigateToSearchResult(pageNumber: result.pageNumber, highlightText: result.highlightText,
                                       occurrence: result.occurrence)
    }
}

/// What can open over the page.
enum ReaderPanel: String, Identifiable {
    case contents, goToPage, search, appearance, ask

    var id: String { rawValue }
}

/// One line of the table of contents.
struct OutlineEntry: Identifiable, Equatable {
    let id: Int
    let title: String
    let page: Int
    let depth: Int
    /// The top-level entry this one is under, or itself.
    let chapter: Int

    static func read(from url: URL) -> [OutlineEntry] {
        guard let document = PDFDocument(url: url), let root = document.outlineRoot else { return [] }
        var entries: [OutlineEntry] = []

        func add(_ item: PDFOutline, depth: Int, chapter: Int?) {
            // Some files nest endlessly or list thousands of figures.
            guard depth < 8, entries.count < 5000 else { return }
            var chapter = chapter
            if let title = item.label?.withoutControlCharacters.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
               let page = (item.destination ?? (item.action as? PDFActionGoTo)?.destination)?.page {
                let index = document.index(for: page)
                if index != NSNotFound {
                    let id = entries.count
                    chapter = chapter ?? id
                    entries.append(OutlineEntry(id: id, title: title, page: index + 1, depth: depth, chapter: chapter!))
                }
            }
            for index in 0 ..< item.numberOfChildren {
                item.child(at: index).map { add($0, depth: depth + 1, chapter: chapter) }
            }
        }
        for index in 0 ..< root.numberOfChildren {
            root.child(at: index).map { add($0, depth: 0, chapter: nil) }
        }
        return entries
    }
}

/// A chapter with the pages it covers.
struct Chapter: Identifiable, Equatable {
    /// Summarizing more pages than this takes several minutes.
    static let longest = 60

    let id: Int
    let title: String
    let pages: ClosedRange<Int>
    var sections: [Chapter] = []

    var isLong: Bool { pages.count > Self.longest }

    static func list(from outline: [OutlineEntry], pageCount: Int) -> [Chapter] {
        let chapters = list(from: outline[...], through: max(pageCount, 1))
        // Some files have the title of the book on top, and the chapters under it.
        if chapters.count == 1, let book = chapters.first, !book.sections.isEmpty { return book.sections }
        return chapters
    }

    private static func list(from entries: ArraySlice<OutlineEntry>, through end: Int) -> [Chapter] {
        guard let depth = entries.map(\.depth).min() else { return [] }
        let tops = entries.indices.filter { entries[$0].depth == depth && entries[$0].page <= end }
            .sorted { entries[$0].page == entries[$1].page ? $0 < $1 : entries[$0].page < entries[$1].page }
        return tops.enumerated().map { number, index in
            let entry = entries[index]
            // Up to the page before the next chapter. Two chapters may share a page.
            let last = max(entry.page, number + 1 < tops.count ? entries[tops[number + 1]].page - 1 : end)
            let inside = entries[(index + 1)...].prefix { $0.depth > depth }
            return Chapter(id: entry.id, title: entry.title, pages: entry.page ... last, sections: list(from: inside, through: last))
        }
    }

    /// What a long document is about, in its own words: the chapters, and in a book with parts what is under them.
    static func titles(of chapters: [Chapter]) -> [String] {
        let detailed = chapters.flatMap { [$0.title] + $0.sections.map { "  " + $0.title } }
        return detailed.count <= 80 ? detailed : chapters.map(\.title)
    }

    /// The chapter around a page, or the section of it when the chapter is long.
    static func current(in chapters: [Chapter], at page: Int) -> Chapter? {
        guard let chapter = chapters.last(where: { $0.pages.contains(page) }) else { return nil }
        return chapter.isLong ? current(in: chapter.sections, at: page) : chapter
    }
}
