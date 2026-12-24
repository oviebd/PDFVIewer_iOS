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
    /// A tap on the page itself, not on a link or a drawing.
    var onTap: (() -> Void)?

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

    func navigateToSearchResult(pageNumber: Int, highlightText: String?, occurrence: Int = 0) {
        coordinator?.navigateToSearchResult(pageNumber: pageNumber, highlightText: highlightText, occurrence: occurrence)
    }

    /// Moves one page back or forward.
    func turnPage(by offset: Int) {
        coordinator?.turnPage(by: offset)
    }
    
    deinit{
        cancellables.removeAll()
    }
}

struct PDFKitView: UIViewRepresentable {
    var pdfURL: URL
    @ObservedObject var settings: PDFSettings
    @Binding var mode: PDFAnnotationSetting

    @ObservedObject var actions: PDFKitViewActions
    /// Room for the floating controls above and below the page.
    var controlInsets: UIEdgeInsets = .zero

    func makeCoordinator() -> Coordinator {
        Coordinator(actions: actions)
    }

    func makeUIView(context: Context) -> UIView {
        let coordinator = context.coordinator
        actions.coordinator = coordinator
        coordinator.show(pdfURL, settings: settings)
        return coordinator.containerView
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let coordinator = context.coordinator
        if coordinator.pdfURL != pdfURL { coordinator.show(pdfURL, settings: settings) }
        coordinator.pdfView.controlInsets = controlInsets
        coordinator.apply(settings)
        coordinator.updateTool(mode)
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    // MARK: - Coordinator

    class Coordinator: NSObject {
        let containerView = PageContainerView()
        var pdfView: SelectablePDFView { containerView.pdfView }
        private(set) var pdfURL: URL?
        private weak var actions: PDFKitViewActions?
        private let annotationManager = PDFAnnotationManager()

        private var overlays: [Int: PageOverlayView] = [:]
        private var history = MarkupHistory()
        private var setting = PDFAnnotationSetting.noneData()
        private var hasUnsavedChanges = false
        private var isShowingSavedDrawing = false
        private var lastNotifiedPage: Int?

        private var isDrawing: Bool { setting.annotationTool != .none }

        private var fingersDraw: Bool {
            MarkupInput.saved.fingersDraw(isPad: containerView.traitCollection.userInterfaceIdiom == .pad,
                                          pencilSeen: MarkupInput.pencilSeen)
        }

        init(actions: PDFKitViewActions) {
            self.actions = actions
            super.init()
            setUpViews()
            observePDFView()
        }

        private func setUpViews() {
            pdfView.pageOverlayViewProvider = self

            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.delegate = self
            tap.cancelsTouchesInView = false
            containerView.addGestureRecognizer(tap)

            for direction in [UISwipeGestureRecognizer.Direction.left, .right] {
                let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped))
                swipe.direction = direction
                swipe.delegate = self
                containerView.addGestureRecognizer(swipe)
            }

            containerView.addGestureRecognizer(PencilDetector { [weak self] in
                guard !MarkupInput.pencilSeen else { return }
                MarkupInput.pencilSeen = true
                self?.applyTool()
            })
        }

        private func observePDFView() {
            pdfView.onExplainRequested = { [weak self] text, pageNumber in
                self?.actions?.selectedText = text
                self?.actions?.selectedPageNumber = pageNumber
                self?.actions?.onExplainRequested?(text, pageNumber)
            }
            pdfView.onReadingPageChanged = { [weak self] in self?.pageChanged() }
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(selectionChanged), name: .PDFViewSelectionChanged, object: pdfView)
            for name in [Notification.Name.PDFViewPageChanged, .PDFViewVisiblePagesChanged] {
                center.addObserver(self, selector: #selector(pageChanged), name: name, object: pdfView)
            }
        }

        // MARK: - Document

        func show(_ url: URL, settings: PDFSettings) {
            pdfURL = url
            overlays = [:]
            history = MarkupHistory()
            updateUndoRedoStates()
            let document = ReaderDocument(url: url)
            document?.readingMode = settings.readingMode
            applyLayout(settings)
            pdfView.document = document
            pdfView.fit(force: true)
            applyColors(settings.readingMode)
        }

        func apply(_ settings: PDFSettings) {
            if (pdfView.displayMode == .singlePage) != settings.turnsPages {
                let page = pdfView.currentPage
                applyLayout(settings)
                pdfView.fit(force: true)
                if let page { pdfView.show(page) }
            }
            if let document = pdfView.document as? ReaderDocument, document.readingMode != settings.readingMode {
                changePageColor(of: document, to: settings.readingMode)
            }
        }

        private func applyLayout(_ settings: PDFSettings) {
            pdfView.displayMode = settings.turnsPages ? .singlePage : .singlePageContinuous
            pdfView.displayDirection = .vertical
            pdfView.pageBreakMargins = UIEdgeInsets(top: 5, left: 0, bottom: 5, right: 0)
            containerView.setNeedsLayout()
            containerView.layoutIfNeeded()
        }

        private func applyColors(_ mode: ReadingMode) {
            containerView.backgroundColor = mode.surroundings
            pdfView.backgroundColor = mode.surroundings
            overlays.values.forEach { $0.adapt(to: mode) }
        }

        /// PDFKit keeps drawn pages. Setting the document again makes it draw them anew.
        private func changePageColor(of document: ReaderDocument, to mode: ReadingMode) {
            let before = containerView.window == nil ? nil : containerView.snapshotView(afterScreenUpdates: false)
            let (place, scale) = (pdfView.place, pdfView.scaleFactor)

            storeVisibleDrawings()
            document.readingMode = mode
            pdfView.document = nil
            pdfView.document = document
            pdfView.scaleFactor = scale
            if let place { pdfView.restore(place) }
            applyColors(mode)

            guard let before else { return }
            before.isUserInteractionEnabled = false
            containerView.addSubview(before)
            UIView.animate(withDuration: 0.25, delay: 0.12, options: []) { before.alpha = 0 } completion: { _ in
                before.removeFromSuperview()
            }
        }

        // MARK: - Page and selection

        @objc private func selectionChanged() {
            guard let text = getSelectedText(),
                  let page = pdfView.currentSelection?.pages.first,
                  let document = pdfView.document else {
                actions?.selectedText = ""
                return
            }
            actions?.selectedText = text
            actions?.selectedPageNumber = document.index(for: page) + 1
        }

        @objc private func pageChanged() {
            guard let page = getCurrentPageNumber(), page != lastNotifiedPage else { return }
            lastNotifiedPage = page
            actions?.notifyPageChange(page)
        }

        @objc private func tapped(_ gesture: UITapGestureRecognizer) {
            let point = gesture.location(in: pdfView)
            if let page = pdfView.page(for: point, nearest: false),
               page.annotation(at: pdfView.convert(point, to: page))?.type == "Link" { return }
            if pdfView.currentSelection != nil || pdfView.highlightedSelections != nil {
                pdfView.clearSelection()
                pdfView.highlightedSelections = nil
                return
            }
            actions?.onTap?()
        }

        @objc private func swiped(_ gesture: UISwipeGestureRecognizer) {
            turnPage(by: gesture.direction == .left ? 1 : -1)
        }

        func turnPage(by offset: Int) {
            guard let current = getCurrentPageNumber(), let count = getTotalPageNumber(),
                  (1 ... count).contains(current + offset) else { return }
            if pdfView.displayMode == .singlePage, !UIAccessibility.isReduceMotionEnabled {
                let slide = CATransition()
                slide.type = .push
                slide.subtype = offset > 0 ? .fromRight : .fromLeft
                slide.duration = 0.28
                slide.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                pdfView.layer.add(slide, forKey: "turnPage")
            }
            goToPage(current + offset)
        }

        // MARK: - Markup

        func updateTool(_ setting: PDFAnnotationSetting) {
            guard setting != self.setting else { return }
            self.setting = setting
            applyTool()
        }

        private func applyTool() {
            pdfView.isDrawingEnabled = isDrawing
            // Turns off text selection, so that it does not compete with the canvas.
            pdfView.isInMarkupMode = isDrawing
            if isDrawing { pdfView.clearSelection() }
            // One finger draws and two scroll. With a Pencil, fingers are free to scroll.
            pdfView.scrollView?.panGestureRecognizer.minimumNumberOfTouches = isDrawing && fingersDraw ? 2 : 1
            overlays.values.forEach(applyTool)
        }

        private func applyTool(to overlay: PageOverlayView) {
            overlay.isUserInteractionEnabled = isDrawing
            overlay.canvas.drawingPolicy = fingersDraw ? .anyInput : .pencilOnly
            if let tool = setting.inkingTool { overlay.canvas.tool = tool }
        }

        private func showSavedDrawing(on overlay: PageOverlayView) {
            guard let url = pdfURL else { return }
            isShowingSavedDrawing = true
            overlay.canvas.drawing = annotationManager.getDrawing(for: overlay.pageIndex, pdfURL: url) ?? PKDrawing()
            isShowingSavedDrawing = false
        }

        private func storeVisibleDrawings() {
            guard let url = pdfURL else { return }
            annotationManager.syncViewsToCache(canvasViews: overlays.mapValues(\.canvas), pdfURL: url)
        }

        func loadAnnotations(from data: Data?, for url: URL) {
            annotationManager.loadAnnotations(from: data, for: url)
            overlays.values.forEach(showSavedDrawing)
        }

        func undo() {
            if let step = history.undo() { restore(step.before, onPage: step.page) }
        }

        func redo() {
            if let step = history.redo() { restore(step.after, onPage: step.page) }
        }

        private func restore(_ drawing: PKDrawing, onPage index: Int) {
            guard let url = pdfURL else { return }
            annotationManager.store(drawing, for: index, pdfURL: url)
            if let overlay = overlays[index] { showSavedDrawing(on: overlay) }
            let isVisible = pdfView.visiblePages.contains { pdfView.document?.index(for: $0) == index }
            if !isVisible { goToPage(index + 1) }
            markupChanged()
        }

        private func markupChanged() {
            hasUnsavedChanges = true
            updateUndoRedoStates()
            actions?.notifyAnnotationEditingFinished()
        }

        private func updateUndoRedoStates() {
            if actions?.canUndo != history.canUndo { actions?.canUndo = history.canUndo }
            if actions?.canRedo != history.canRedo { actions?.canRedo = history.canRedo }
        }

        func savePendingChanges() {
            if hasUnsavedChanges { saveToDB() }
        }

        func saveToDB(completion: ((Bool) -> Void)? = nil) {
            hasUnsavedChanges = false
            storeVisibleDrawings()
            actions?.onAnnotationEditFinished?()
            completion?(pdfURL != nil)
        }

        func saveAnnotatedCopy(completion: @escaping (URL?) -> Void) {
            // A plain document: the export must not pick up the page color.
            guard let url = pdfURL else { return completion(nil) }
            storeVisibleDrawings()
            let (manager, drawings) = (annotationManager, annotationManager.drawings(for: url))
            DispatchQueue.global(qos: .userInitiated).async {
                completion(PDFDocument(url: url).flatMap {
                    manager.exportFlattenedPDF(pdfDocument: $0, drawings: drawings, originalURL: url)
                })
            }
        }

        // MARK: - Moving around

        /// Zooms relative to what is on screen. The fit scale differs per device and page size,
        /// so absolute steps from 1.0 jumped, or even went the wrong way.
        func zoom(by factor: CGFloat) {
            pdfView.scaleFactor = min(max(pdfView.scaleFactor * factor, pdfView.minScaleFactor), pdfView.maxScaleFactor)
        }

        func goToPage(_ number: Int) {
            guard number > 0, let page = pdfView.document?.page(at: number - 1) else { return }
            pdfView.show(page)
            pageChanged()
        }

        func getTotalPageNumber() -> Int? {
            pdfView.document?.pageCount
        }

        func getCurrentPageNumber() -> Int? {
            guard let page = pdfView.readingPage, let index = pdfView.document?.index(for: page),
                  index != NSNotFound else { return nil }
            return index + 1
        }

        func getSelectedText() -> String? {
            guard let text = pdfView.currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return nil
            }
            return text
        }

        func navigateToSearchResult(pageNumber: Int, highlightText: String?, occurrence: Int) {
            goToPage(pageNumber)
            guard pageNumber > 0, let page = pdfView.document?.page(at: pageNumber - 1),
                  let highlightText, let text = page.string,
                  let range = text.ranges(ofText: highlightText).dropFirst(occurrence).first ?? text.ranges(ofText: highlightText).first,
                  let selection = page.selection(for: NSRange(range, in: text)) else { return }
            selection.color = MarkupColor.yellow.uiColor
            pdfView.highlightedSelections = [selection]
            pdfView.reveal(selection)
        }

        /// Must be called when the view goes away.
        func tearDown() {
            savePendingChanges()
            NotificationCenter.default.removeObserver(self)
        }
    }
}

// MARK: - Drawing layers

extension PDFKitView.Coordinator: PDFPageOverlayViewProvider {
    func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
        guard let document = view.document else { return nil }
        let index = document.index(for: page)
        guard index != NSNotFound else { return nil }
        if let overlay = overlays[index] { return overlay }

        let overlay = PageOverlayView(page: page, pageIndex: index, box: view.displayBox)
        overlay.adapt(to: (document as? ReaderDocument)?.readingMode ?? .normal)
        overlay.canvas.delegate = self
        overlays[index] = overlay
        showSavedDrawing(on: overlay)
        applyTool(to: overlay)
        return overlay
    }

    func pdfView(_ pdfView: PDFView, willEndDisplayingOverlayView overlayView: UIView, for page: PDFPage) {
        guard let overlay = overlayView as? PageOverlayView, overlays[overlay.pageIndex] === overlay else { return }
        if let url = pdfURL { annotationManager.store(overlay.canvas.drawing, for: overlay.pageIndex, pdfURL: url) }
        overlays[overlay.pageIndex] = nil
    }
}

extension PDFKitView.Coordinator: PKCanvasViewDelegate {
    func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
        history.beginGesture()
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isShowingSavedDrawing, let url = pdfURL,
              let index = overlays.first(where: { $0.value.canvas === canvasView })?.key else { return }
        let before = annotationManager.getDrawing(for: index, pdfURL: url) ?? PKDrawing()
        guard before != canvasView.drawing else { return }
        history.record(page: index, before: before, after: canvasView.drawing)
        annotationManager.store(canvasView.drawing, for: index, pdfURL: url)
        markupChanged()
    }
}

extension PDFKitView.Coordinator: UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        if gesture is UISwipeGestureRecognizer {
            // Zoomed in, a swipe moves around the page.
            return pdfView.displayMode == .singlePage && pdfView.isFitted && !isDrawing
        }
        return !isDrawing
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    /// A double tap zooms or selects a word. It is not two single taps.
    func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        gesture is UITapGestureRecognizer && ((other as? UITapGestureRecognizer)?.numberOfTapsRequired ?? 0) > 1
    }
}

extension String {
    /// Every place `text` occurs, ignoring case and accents.
    func ranges(ofText text: String) -> [Range<String.Index>] {
        guard !text.isEmpty else { return [] }
        var (found, start): ([Range<String.Index>], String.Index) = ([], startIndex)
        while let range = range(of: text, options: [.caseInsensitive, .diacriticInsensitive], range: start ..< endIndex) {
            found.append(range)
            start = range.upperBound
        }
        return found
    }
}
