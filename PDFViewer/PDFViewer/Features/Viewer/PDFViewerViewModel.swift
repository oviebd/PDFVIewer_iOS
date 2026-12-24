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
    /// The panel over the page on iPhone, or in a popover on iPad.
    @Published var panel: ReaderPanel?
    /// The docked Ask panel on iPad.
    @Published var isAskDocked = false
    @Published private(set) var indexStatus: DocumentIndexStatus?

    private var repository: PDFRepositoryProtocol
    private var cancellables = Set<AnyCancellable>()
    private var backgroundCancellables = Set<AnyCancellable>()
    static let turnsPagesKey = "readerTurnsPages"
    private let pageChangeSubject = PassthroughSubject<Int, Never>()
    private let indexService: DocumentIndexServiceProtocol
    private var indexingTask: Task<Void, Never>?

    init(
        pdfFile: PDFModelData,
        repository: PDFRepositoryProtocol,
        indexService: DocumentIndexServiceProtocol = DocumentIndexService()
    ) {
        let initialActions = PDFKitViewActions()
        let resolvedURL = pdfFile.resolveSecureURL()
        
        self.pdfData = pdfFile
        self.currentPDF = resolvedURL
        self.repository = repository
        self.actions = initialActions
        self.indexService = indexService
        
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
        indexService.cancelIndexing(documentID: pdfData.key)
        indexingTask?.cancel()
        indexingTask = nil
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
            }
        }
    }

    func goToPage() {
        actions.goPage(pageNumber: pdfData.lastOpenedPage)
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

    func startDocumentIndexing() {
        guard let url = currentPDF else { return }
        indexService.cancelIndexing(documentID: pdfData.key)
        indexingTask = indexService.startIndexing(
            url: url,
            documentID: pdfData.key,
            priorityPage: currentPage
        ) { [weak self] status in
            self?.indexStatus = status
        }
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
            if let title = item.label?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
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
