//
//  PDFKitView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 25/3/25.
//

import Combine
import PDFKit
import PencilKit
import SwiftUI

class PDFKitViewActions: ObservableObject {
    fileprivate weak var coordinator: PDFKitView.Coordinator?
    fileprivate let annotationEditFinishedPublisher = PassthroughSubject<Void, Never>()
    private var cancellables = Set<AnyCancellable>()

    @Published var canUndo: Bool = false
    @Published var canRedo: Bool = false
    @Published var selectedText: String = ""
    @Published var selectedPageNumber: Int = 1

    var onPageChanged: ((Int) -> Void)?
    var onAnnotationEditFinished: (() -> Void)?
    var onExplainRequested: ((String, Int) -> Void)?

    init() {
        annotationEditFinishedPublisher
            .debounce(for: .seconds(5), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                self?.save()
            }
            .store(in: &cancellables)
    }

    func save(completion: ((Bool) -> Void)? = nil) {
        coordinator?.saveToDB(completion: completion)
    }

    func loadAnnotations(from data: Data?, for url: URL) {
        coordinator?.loadAnnotations(from: data, for: url)
    }
    
    func savePendingChanges() {
        coordinator?.savePendingChanges()
    }

    func zoom(by factor: CGFloat) {
        coordinator?.zoom(by: factor)
    }

    func goPage(pageNumber: Int) {
        coordinator?.goToPage(pageNumber)
    }

    func undo() {
        coordinator?.undo()
    }

    func redo() {
        coordinator?.redo()
    }

    func getCurrentPageNumber() -> Int? {
        return coordinator?.getCurrentPageNumber()
    }

    func getTotalPageNumber() -> Int? {
        return coordinator?.getTotalPageNumber()
    }

    func notifyPageChange(_ page: Int) {
        onPageChanged?(page)
    }

    func notifyAnnotationEditingFinished() {
        annotationEditFinishedPublisher.send()
    }
    
    func exportAnnotatedPdf(completion: @escaping (URL?) -> Void) {
        coordinator?.saveAnnotatedCopy(completion: completion)
    }

    func getSelectedText() -> String? {
        coordinator?.getSelectedText()
    }

    func getPageText(pageNumber: Int) -> String? {
        coordinator?.getPageText(pageNumber: pageNumber)
    }

    func navigateToSearchResult(pageNumber: Int, highlightText: String?) {
        coordinator?.navigateToSearchResult(pageNumber: pageNumber, highlightText: highlightText)
    }
    
    deinit{
        cancellables.removeAll()
    }
}

class UndoableCanvasView: PKCanvasView {
    var injectedUndoManager: UndoManager?
    override var undoManager: UndoManager? {
        return injectedUndoManager ?? super.undoManager
    }
}

struct PDFKitView: UIViewRepresentable {
    var pdfURL: URL
    @ObservedObject var settings: PDFSettings
    @Binding var mode: PDFAnnotationSetting

    @ObservedObject var actions: PDFKitViewActions

    func makeCoordinator() -> Coordinator {
        Coordinator(actions: actions)
    }
    

    func makeUIView(context: Context) -> UIView {
        let containerView = UIView()
        containerView.clipsToBounds = true
        
        let pdfView = SelectablePDFView()
        pdfView.document = PDFDocument(url: pdfURL)
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        pdfView.translatesAutoresizingMaskIntoConstraints = false
        
        // Apply initial settings
        pdfView.autoScales = settings.autoScales
        context.coordinator.lastAutoScales = settings.autoScales
        pdfView.displayMode = settings.displayMode
        pdfView.displayDirection = settings.displayDirection
        
        containerView.addSubview(pdfView)

        let canvasContainerView = UIView()
        canvasContainerView.backgroundColor = .clear
        canvasContainerView.isUserInteractionEnabled = false
        canvasContainerView.clipsToBounds = true
        canvasContainerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(canvasContainerView)

        NSLayoutConstraint.activate([
            pdfView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            pdfView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            pdfView.topAnchor.constraint(equalTo: containerView.topAnchor),
            pdfView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            
            canvasContainerView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            canvasContainerView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            canvasContainerView.topAnchor.constraint(equalTo: containerView.topAnchor),
            canvasContainerView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])

        context.coordinator.pdfView = pdfView
        context.coordinator.canvasContainerView = canvasContainerView
        context.coordinator.containerView = containerView
        context.coordinator.pdfURL = pdfURL
        context.coordinator.setup()

        actions.coordinator = context.coordinator
        context.coordinator.startPollingPageChanges()

        return containerView
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        guard let pdfView = context.coordinator.pdfView else { return }
        context.coordinator.pdfURL = pdfURL
        
        if pdfView.document?.documentURL != pdfURL {
            pdfView.document = PDFDocument(url: pdfURL)
            context.coordinator.refreshDocument()
        }

        // Apply settings conditionally to avoid resetting zoom
        if context.coordinator.lastAutoScales != settings.autoScales {
            pdfView.autoScales = settings.autoScales
            context.coordinator.lastAutoScales = settings.autoScales
        }
        
        pdfView.displayMode = settings.displayMode
        pdfView.displayDirection = settings.displayDirection
        
        context.coordinator.updateTool(mode)
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    // MARK: - Coordinator Keeps Objects Alive

    class Coordinator: NSObject, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
        var pdfView: SelectablePDFView?
        var canvasContainerView: UIView?
        var containerView: UIView?
        weak var actions: PDFKitViewActions?
        var pdfURL: URL?
        private let annotationManager = PDFAnnotationManager()
        
        var canvasViews: [Int: PKCanvasView] = [:]
        var pageOriginalSizes: [Int: CGSize] = [:]
        var displayLink: CADisplayLink?
        private var timerPublisher: AnyCancellable?
        private let pdfSaveQueue = DispatchQueue(label: "com.yourapp.pdfSaveQueue")
        private let annotationUndoManager = UndoManager()
        var lastAutoScales: Bool?
        private var hasUnsavedChanges = false

        init(actions: PDFKitViewActions) {
            self.actions = actions
            super.init()
        }

        func setup() {
            guard let pdfView = pdfView else { return }
            
            refreshDocument()

            pdfView.onExplainRequested = { [weak self] text, pageNumber in
                self?.actions?.selectedText = text
                self?.actions?.selectedPageNumber = pageNumber
                self?.actions?.onExplainRequested?(text, pageNumber)
            }
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(selectionChanged),
                name: .PDFViewSelectionChanged,
                object: pdfView
            )
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(pdfViewChanged),
                name: .PDFViewPageChanged,
                object: pdfView
            )
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(pdfViewChanged),
                name: .PDFViewScaleChanged,
                object: pdfView
            )
            
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(pdfViewChanged),
                name: .PDFViewVisiblePagesChanged,
                object: pdfView
            )
            
            startDisplayLink()
        }
        
        func refreshDocument() {
          
            canvasViews.values.forEach { $0.removeFromSuperview() }
            canvasViews.removeAll()
            pageOriginalSizes.removeAll() // We don't need this pre-calculated anymore
            
            // Refresh canvases from memory cache (in case they were loaded by ViewModel)
            refreshCanvasesFromCache()
            
            // Initial layout update
            updateCanvasFrames()
        }
        
        func startDisplayLink() {
            displayLink = CADisplayLink(target: self, selector: #selector(updateCanvasFrames))
            displayLink?.add(to: .main, forMode: .common)
        }
        
        func stopDisplayLink() {
            displayLink?.invalidate()
            displayLink = nil
        }
        
        @objc func selectionChanged() {
            guard let pdfView = pdfView,
                  let selection = pdfView.currentSelection,
                  let text = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty,
                  let page = selection.pages.first,
                  let document = pdfView.document else {
                actions?.selectedText = ""
                return
            }
            actions?.selectedText = text
            actions?.selectedPageNumber = document.index(for: page) + 1
        }

        @objc func pdfViewChanged() {
            updateCanvasFrames()
            if let page = getCurrentPageNumber() {
                actions?.notifyPageChange(page)
            }
        }
        
        @objc func updateCanvasFrames() {
            guard let pdfView = pdfView, let containerView = containerView, let document = pdfView.document else { return }
            
            // 1. Identify currently visible pages
            let visiblePages = pdfView.visiblePages
            var visiblePageIndices = Set<Int>()
            
            for page in visiblePages {
                let index = document.index(for: page)
                if index != NSNotFound {
                    visiblePageIndices.insert(index)
                }
            }
            
            // 2. Remove canvases for pages that are no longer visible
            let currentIndices = Set(canvasViews.keys)
            let indicesToRemove = currentIndices.subtracting(visiblePageIndices)
            
            for index in indicesToRemove {
                if let canvasView = canvasViews[index] {
                    // Save latest changes to cache before removing view
                    if let url = pdfURL {
                        annotationManager.updateCache(for: index, canvasView: canvasView, pdfURL: url)
                    }
                    canvasView.removeFromSuperview()
                    canvasViews.removeValue(forKey: index)
                }
            }
            
            // 3. Add/Update canvases for visible pages
            for pageIndex in visiblePageIndices {
                guard let page = document.page(at: pageIndex) else { continue }
                let pageBounds = page.bounds(for: .mediaBox)
                let displayedPageFrame = pdfView.convert(pageBounds, from: page)
                
                // Create canvas if needed
                if canvasViews[pageIndex] == nil {
                    let canvasView = UndoableCanvasView()
                    canvasView.injectedUndoManager = annotationUndoManager
                    canvasView.backgroundColor = .clear
                    canvasView.isOpaque = false
                    canvasView.drawingPolicy = .anyInput
                    canvasView.delegate = self
                    
                    // Set correct tool (we need to access the current mode logic here)
                    // Since 'mode' is not directly accessible in Coordinator, we rely on updateTool being called or default
                    // We can re-apply the current tool state if we had access to it.
                    // Ideally, we store the current tool in the Coordinator.
                    if let tool = self.currentTool {
                        canvasView.tool = tool
                        canvasView.isUserInteractionEnabled = self.isDrawingEnabled
                    } else {
                        canvasView.isUserInteractionEnabled = false
                    }

                    canvasView.bounds = CGRect(origin: .zero, size: pageBounds.size)
                    
                    // Load drawing from cache
                    if let url = pdfURL, let drawing = annotationManager.getDrawing(for: pageIndex, pdfURL: url) {
                        canvasView.drawing = drawing
                    }
                    
                    canvasContainerView?.addSubview(canvasView)
                    canvasViews[pageIndex] = canvasView
                }
                
                // Update frame
                if let canvasView = canvasViews[pageIndex] {
                     let visibleBounds = containerView.bounds
                     // Optimization: Only show if actually intersecting visible area (though visiblePages check covers mostly)
                     if visibleBounds.intersects(displayedPageFrame) {
                         canvasView.isHidden = false
                         let scaleX = displayedPageFrame.width / pageBounds.width
                         let scaleY = displayedPageFrame.height / pageBounds.height
                         canvasView.center = CGPoint(x: displayedPageFrame.midX, y: displayedPageFrame.midY)
                         canvasView.transform = CGAffineTransform(scaleX: scaleX, y: scaleY)
                     } else {
                         canvasView.isHidden = true
                     }
                }
            }
        }

        // We need to store current tool state to apply to new canvases
        var currentTool: PKTool?
        var isDrawingEnabled: Bool = false

        func startPollingPageChanges() {
            timerPublisher?.cancel()
            timerPublisher = Timer.publish(every: 0.1, on: .main, in: .common)
                .autoconnect()
                .map { [weak self] _ -> Int? in
                    self?.getCurrentPageNumber()
                }
                .compactMap { $0 }
                .removeDuplicates()
                .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
                .sink { [weak self] currentIndex in
                    self?.actions?.notifyPageChange(currentIndex)
                }
        }

        func updateTool(_ setting: PDFAnnotationSetting) {
            let tool: PKTool
            let isDrawingEnabled = setting.annotationTool != .none
            self.isDrawingEnabled = isDrawingEnabled
            pdfView?.isDrawingEnabled = isDrawingEnabled
            
            switch setting.annotationTool {
            case .pen:
                tool = PKInkingTool(.pen, color: setting.color, width: setting.lineWidth)
            case .pencil:
                tool = PKInkingTool(.pencil, color: setting.color, width: setting.lineWidth)
            case .highlighter:
                tool = PKInkingTool(.marker, color: setting.color, width: setting.lineWidth)
            case .eraser:
                tool = PKEraserTool(.vector)
            default:
                tool = PKInkingTool(.pen, color: .clear, width: 0)
            }
            self.currentTool = tool
            
            pdfView?.isUserInteractionEnabled = !isDrawingEnabled
            canvasContainerView?.isUserInteractionEnabled = isDrawingEnabled
            
            for canvasView in canvasViews.values {
                canvasView.tool = tool
                canvasView.isUserInteractionEnabled = isDrawingEnabled
            }
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            // Find page index for this canvas
            if let index = canvasViews.first(where: { $0.value === canvasView })?.key, let url = pdfURL {
                 annotationManager.updateCache(for: index, canvasView: canvasView, pdfURL: url)
            }
            hasUnsavedChanges = true
            updateUndoRedoStates()
            actions?.notifyAnnotationEditingFinished()
        }

        func loadAnnotations(from data: Data?, for url: URL) {
            // Relaxed check: always attempt to load/update cache if data is provided,
            // even if the URL already exists in the cache.
            // If data is nil, it will clear annotations for the given URL.
            annotationManager.loadAnnotations(from: data, for: url)
            refreshCanvasesFromCache()
        }

        private func refreshCanvasesFromCache() {
            guard let url = pdfURL else { return }
            for (pageIndex, canvasView) in canvasViews {
                canvasView.drawing = annotationManager.getDrawing(for: pageIndex, pdfURL: url) ?? PKDrawing()
            }
        }

        func savePendingChanges() {
            if hasUnsavedChanges { saveToDB() }
        }

        func saveToDB(completion: ((Bool) -> Void)? = nil) {
            guard let url = pdfURL else {
                completion?(false)
                return
            }
            
            hasUnsavedChanges = false

            // Sync active views to cache first
            annotationManager.syncViewsToCache(canvasViews: canvasViews, pdfURL: url)
            
            // Trigger the ViewModel to save to DB
            // We can do this via the actions publisher or a callback
            actions?.onAnnotationEditFinished?()
            completion?(true)
        }

        func saveAnnotatedCopy(completion: @escaping (URL?) -> Void) {
            guard let pdfView = pdfView,
                  let document = pdfView.document,
                  let url = pdfURL else {
                completion(nil)
                return
            }
            
            // Sync active views to cache first to ensure latest drawings are included
            annotationManager.syncViewsToCache(canvasViews: canvasViews, pdfURL: url)
            
            let savedURL = annotationManager.exportFlattenedPDF(
                pdfDocument: document,
                canvasViews: canvasViews,
                originalURL: url
            )
            completion(savedURL)
        }

        /// Zooms relative to what is on screen. The fit scale differs per device and page size,
        /// so absolute steps from 1.0 jumped, or even went the wrong way.
        func zoom(by factor: CGFloat) {
            guard let pdfView else { return }
            let fit = pdfView.scaleFactorForSizeToFit
            let range = min(fit, 1) * 0.5 ... max(fit, 1) * 5
            pdfView.scaleFactor = min(max(pdfView.scaleFactor * factor, range.lowerBound), range.upperBound)
        }

        func goToPage(_ number: Int) {
            guard let pdfView = pdfView,
                  let document = pdfView.document,
                  number > 0, number <= document.pageCount,
                  let page = document.page(at: number - 1) else { return }
            pdfView.go(to: page)
        }

        func updateUndoRedoStates() {
            actions?.canUndo = annotationUndoManager.canUndo
            actions?.canRedo = annotationUndoManager.canRedo
        }

        func getTotalPageNumber() -> Int? {
            return pdfView?.document?.pageCount
        }

        func undo() {
            annotationUndoManager.undo()
            updateUndoRedoStates()
        }

        func redo() {
            annotationUndoManager.redo()
            updateUndoRedoStates()
        }

        func getCurrentPageNumber() -> Int? {
            guard let pdfView = pdfView, let currentPage = pdfView.currentPage,
                  let index = pdfView.document?.index(for: currentPage) else {
                return nil
            }
            return index + 1
        }

        func getSelectedText() -> String? {
            guard let text = pdfView?.currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return nil
            }
            return text
        }

        func getPageText(pageNumber: Int) -> String? {
            guard let document = pdfView?.document else { return nil }
            let index = pageNumber - 1
            guard index >= 0, index < document.pageCount else { return nil }
            return document.page(at: index)?.string
        }

        func navigateToSearchResult(pageNumber: Int, highlightText: String?) {
            goToPage(pageNumber)
            guard let pdfView = pdfView,
                  let document = pdfView.document,
                  pageNumber > 0,
                  pageNumber <= document.pageCount,
                  let page = document.page(at: pageNumber - 1) else {
                return
            }

            if let highlightText,
               !highlightText.isEmpty,
               let pageText = page.string,
               let range = pageText.range(of: highlightText, options: .caseInsensitive) {
                let nsRange = NSRange(range, in: pageText)
                if let selection = page.selection(for: nsRange) {
                    pdfView.currentSelection = selection
                    pdfView.go(to: selection)
                    pdfView.setCurrentSelection(selection, animate: true)
                } else {
                    pdfView.go(to: page)
                }
            } else {
                pdfView.go(to: page)
            }
        }

        /// Must be called when the view goes away: the display link retains this object,
        /// so `deinit` alone would never run.
        func tearDown() {
            savePendingChanges()
            stopDisplayLink()
            timerPublisher?.cancel()
            NotificationCenter.default.removeObserver(self)
        }

        deinit {
            NotificationCenter.default.removeObserver(self)
        }
    }
}
