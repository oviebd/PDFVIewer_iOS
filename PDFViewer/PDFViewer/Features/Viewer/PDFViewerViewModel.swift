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
    @Published var readingMode: ReadingMode = .normal
    @Published var showControls = true
    @Published var showBrightnessControls = false
    @Published var actions: PDFKitViewActions
    @Published var settings = PDFSettings()
    @Published var displayBrightness: CGFloat = 100
    @Published var pageProgressText: String = ""
    @Published var showGoToPageDialog: Bool = false
    @Published var showAIAssistant = false
    @Published var activeAIRoute: AIFeatureRoute?
    @Published var showExplainSheet = false
    @Published var explainSelectionText = ""
    @Published var explainPageNumber = 1
    @Published private(set) var indexStatus: DocumentIndexStatus?

    private var repository: PDFRepositoryProtocol
    private var cancellables = Set<AnyCancellable>()
    private var backgroundCancellables = Set<AnyCancellable>()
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
        
        self.annotationViewModel = AnnotationViewModel(pdfData: pdfFile, currentPDF: resolvedURL, actions: initialActions, repository: repository)
        
        readingMode = ReadingMode(rawValue: UserDefaultsHelper.shared.savedReadingMode ?? "") ?? .normal
        displayBrightness = UserDefaultsHelper.shared.savedBrightness

        initialActions.onExplainRequested = { [weak self] text, pageNumber in
            self?.presentExplain(selectedText: text, pageNumber: pageNumber)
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
            .debounce(for: .seconds(5), scheduler: RunLoop.main)
            .sink { [weak self] page in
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
    
    func onReadingModeChanged(readingMode: ReadingMode) {
        UserDefaultsHelper.shared.savedReadingMode = readingMode.rawValue
        self.readingMode = readingMode
    }

    private static let zoomStep: CGFloat = 1.25

    func zoomIn() {
        actions.zoom(by: Self.zoomStep)
    }

    func zoomOut() {
        actions.zoom(by: 1 / Self.zoomStep)
    }

    func getBrightnessOpacity() -> CGFloat {
        let brightnessPercentage: CGFloat = displayBrightness / 100
        let brightness = 1.0  - brightnessPercentage
        UserDefaultsHelper.shared.savedBrightness = displayBrightness
        return brightness
    }

    func preparePageProgressText() {
        let currentPage = actions.getCurrentPageNumber() ?? 0
        let totalPageCount = actions.getTotalPageNumber() ?? 0
        pageProgressText = "\(currentPage)/\(totalPageCount)"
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
        
        actions.onPageChanged = { [weak self] _ in
            self?.preparePageProgressText()
            self?.saveLastOpenedPageNumberInDb()
        }
    }

    func goToPage() {
        actions.goPage(pageNumber: pdfData.lastOpenedPage)
    }

    func jumpToPage(_ page: Int) {
        actions.goPage(pageNumber: page)
    }

    func getTotalPages() -> Int {
        return actions.getTotalPageNumber() ?? 0
    }

    func currentPageNumber() -> Int {
        actions.getCurrentPageNumber() ?? pdfData.lastOpenedPage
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
            priorityPage: currentPageNumber()
        ) { [weak self] status in
            self?.indexStatus = status
        }
    }

    func presentExplain(selectedText: String, pageNumber: Int) {
        explainSelectionText = selectedText
        explainPageNumber = pageNumber
        showExplainSheet = true
    }

    func openAIRoute(_ route: AIFeatureRoute) {
        showAIAssistant = false
        activeAIRoute = route
    }

    func navigateToPage(_ page: Int, highlightText: String? = nil) {
        if let highlightText {
            actions.navigateToSearchResult(pageNumber: page, highlightText: highlightText)
        } else {
            jumpToPage(page)
        }
    }

    func dismissAIRoute() {
        activeAIRoute = nil
    }
}
