//
//  SelectablePDFView.swift
//  PDFViewer
//

import PDFKit
import UIKit

/// Holds the page. PDFKit always makes a single page as large as its view, so when pages
/// are turned, that view ends where the floating controls begin.
final class PageContainerView: UIView {
    let pdfView = SelectablePDFView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        addSubview(pdfView)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let turnsPages = pdfView.displayMode == .singlePage
        // A page that is zoomed in may still reach under the controls.
        pdfView.clipsToBounds = !turnsPages
        pdfView.scrollView?.clipsToBounds = !turnsPages
        // A phone on its side is too short to give any height away.
        guard turnsPages, bounds.height > 500 else { return pdfView.frame = bounds }
        let controls = pdfView.controlInsets
        pdfView.frame = bounds.inset(by: UIEdgeInsets(top: controls.top + safeAreaInsets.top, left: 0,
                                                      bottom: controls.bottom + safeAreaInsets.bottom, right: 0))
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }
}

final class SelectablePDFView: PDFView {
    var onExplainRequested: ((String, Int) -> Void)?
    var isDrawingEnabled = false

    /// Lines get hard to follow on wide screens, so a page only grows this wide on its own.
    private static let widestFit: CGFloat = 860

    private var fittedSize: CGSize = .zero
    private(set) var fitScale: CGFloat = 0
    /// Where to go once the view has a size. PDFKit forgets it if the page is not laid out yet.
    private var pendingPage: PDFPage?
    /// The page that was asked for, and where that put it.
    private var shown: (page: PDFPage, offset: CGFloat, insets: UIEdgeInsets, time: CFTimeInterval)?
    private var knownPageWidth: (document: PDFDocument, width: CGFloat)?
    private weak var watchedScrollView: UIScrollView?
    private var offsetObservation: NSKeyValueObservation?
    private var wasAtEnd = false
    var onReadingPageChanged: (() -> Void)?

    /// Room for the floating controls, so a page can be scrolled clear of them.
    /// Left and right only make the page narrower.
    var controlInsets: UIEdgeInsets = .zero {
        didSet {
            guard controlInsets != oldValue else { return }
            superview?.setNeedsLayout()
            fit()
        }
    }

    var isFitted: Bool {
        // PDFKit fits a single page by itself.
        let fit = displayMode == .singlePage ? scaleFactorForSizeToFit : fitScale
        return fitScale == 0 || abs(scaleFactor - fit) < fit * 0.02
    }

    /// PDFKit's own scroll view.
    var scrollView: UIScrollView? { subviews.lazy.compactMap { $0 as? UIScrollView }.first }

    override func layoutSubviews() {
        super.layoutSubviews()
        watchForTheEnd()
        if bounds.size != fittedSize { fit() }
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        // The scroll view inside only knows about the change after this.
        DispatchQueue.main.async { [weak self] in self?.adaptToEdges() }
    }

    /// The space for the status bar and home indicator can arrive after a page was placed.
    private func adaptToEdges() {
        guard displayMode != .singlePage, let scrollView, let shown, scrollView.adjustedContentInset != shown.insets else { return }
        let time = shown.time
        // The edges change a few times while the page grows out of its cover. Later on, a page
        // is only placed again if it is still where it was put.
        guard CACurrentMediaTime() - time < 1.5 || abs(shown.offset - scrollView.contentOffset.y) < 1 else { return }
        show(shown.page)
        self.shown?.time = time
    }

    /// Fits the page to the view, unless the reader has zoomed. Keeps the place on the page.
    func fit(force: Bool = false) {
        guard document != nil, bounds.width > 0, bounds.height > 0 else { return }
        let keepsZoom = !force && !isFitted
        let place = fittedSize == .zero ? nil : self.place
        fittedSize = bounds.size

        var scale = scaleFactorForSizeToFit
        if displayMode == .singlePageContinuous, let width = usualPageWidth {
            scale = min(bounds.width - controlInsets.left - controlInsets.right, Self.widestFit) / width
        }
        guard scale > 0, scale.isFinite else { return }

        fitScale = scale
        minScaleFactor = min(scale, 1) * 0.5
        maxScaleFactor = max(scale, 1) * 5
        if !keepsZoom { scaleFactor = scale }
        applyInsets()
        layoutDocumentView()
        if let page = pendingPage {
            pendingPage = nil
            show(page)
        } else if let place {
            restore(place)
        }
    }

    /// The width most pages have. A cover or a fold-out map often has another one.
    private var usualPageWidth: CGFloat? {
        guard let document else { return nil }
        if let known = knownPageWidth, known.document === document { return known.width }
        // A few pages from all over the document will do. Going through a whole book takes too long.
        let step = max(1, document.pageCount / 24)
        let widths = stride(from: 0, to: document.pageCount, by: step).compactMap { index -> CGFloat? in
            guard let page = document.page(at: index) else { return nil }
            let size = page.bounds(for: displayBox).size
            let width = (page.rotation % 180 == 0 ? size.width : size.height).rounded()
            return width > 0 ? width : nil
        }
        let counts = Dictionary(widths.map { ($0, 1) }, uniquingKeysWith: +)
        guard let width = counts.max(by: { ($0.value, $0.key) < ($1.value, $1.key) })?.key else { return nil }
        knownPageWidth = (document, width)
        return width
    }

    private func applyInsets() {
        guard let scrollView else { return }
        let insets = UIEdgeInsets(top: controlInsets.top, left: 0, bottom: controlInsets.bottom, right: 0)
        scrollView.contentInset = displayMode == .singlePage ? .zero : insets
        scrollView.verticalScrollIndicatorInsets = insets
    }

    // MARK: - Place

    /// The page under the top edge, and how far down it that edge is.
    struct Place {
        let page: PDFPage
        let fraction: CGFloat
    }

    /// Just below the floating controls, where reading starts.
    private var topLine: CGFloat {
        displayMode == .singlePage ? 0 : (scrollView?.adjustedContentInset.top ?? 0)
    }

    var place: Place? {
        let line = CGPoint(x: bounds.midX, y: topLine + 1)
        guard let page = displayMode == .singlePage ? currentPage : page(for: line, nearest: true) else { return nil }
        let frame = convert(page.bounds(for: displayBox), from: page)
        guard frame.height > 0 else { return Place(page: page, fraction: 0) }
        return Place(page: page, fraction: min(max((topLine - frame.minY) / frame.height, 0), 1))
    }

    /// Puts the top of the page just below the controls.
    func show(_ page: PDFPage) {
        guard fittedSize != .zero else {
            pendingPage = page
            return
        }
        go(to: page)
        restore(Place(page: page, fraction: 0))
        shown = scrollView.map { (page, $0.contentOffset.y, $0.adjustedContentInset, CACurrentMediaTime()) }
    }

    /// The page being read. The last pages can't reach the top of the screen, so a page that was
    /// asked for counts until the reader scrolls, and the end of the document is the last page.
    var readingPage: PDFPage? {
        guard displayMode != .singlePage, let scrollView else { return currentPage }
        if let shown, shown.page.document === document, abs(shown.offset - scrollView.contentOffset.y) < 1 { return shown.page }
        if isAtEnd, let document { return document.page(at: document.pageCount - 1) }
        return place?.page ?? currentPage
    }

    private var isAtEnd: Bool {
        guard let scrollView, scrollView.contentSize.height > 0 else { return false }
        let (lowest, highest) = offsetRange(of: scrollView)
        return highest > lowest && scrollView.contentOffset.y >= highest - 1
    }

    private func offsetRange(of scrollView: UIScrollView) -> (lowest: CGFloat, highest: CGFloat) {
        let insets = scrollView.adjustedContentInset
        return (-insets.top, max(-insets.top, scrollView.contentSize.height + insets.bottom - scrollView.bounds.height))
    }

    /// PDFKit only reports pages appearing and disappearing, and the last page is often in view already.
    private func watchForTheEnd() {
        guard let scrollView, scrollView !== watchedScrollView else { return }
        watchedScrollView = scrollView
        offsetObservation = scrollView.observe(\.contentOffset) { [weak self] _, _ in
            guard let self else { return }
            if watchedScrollView?.isDragging == true { shown = nil }
            guard isAtEnd != wasAtEnd else { return }
            wasAtEnd.toggle()
            onReadingPageChanged?()
        }
    }

    func restore(_ place: Place) {
        guard displayMode != .singlePage else { return go(to: place.page) }
        layoutDocumentView()
        guard let scrollView else { return go(to: place.page) }
        let frame = convert(place.page.bounds(for: displayBox), from: place.page)
        let (lowest, highest) = offsetRange(of: scrollView)
        let target = scrollView.contentOffset.y + frame.minY + frame.height * place.fraction - topLine
        scrollView.contentOffset.y = min(max(target, lowest), highest)
        // One wide page makes the whole document wider than the screen.
        let room = scrollView.contentSize.width - scrollView.bounds.width
        if isFitted, room > 0 { scrollView.contentOffset.x = min(max(scrollView.contentOffset.x + frame.midX - bounds.midX, 0), room) }
    }

    /// Scrolls just far enough to show the text clear of the controls.
    func reveal(_ selection: PDFSelection) {
        guard displayMode != .singlePage, let page = selection.pages.first, let scrollView else { return go(to: selection) }
        let frame = convert(selection.bounds(for: page), from: page)
        let insets = scrollView.adjustedContentInset
        let clear = bounds.inset(by: UIEdgeInsets(top: insets.top + 24, left: 0, bottom: insets.bottom + 24, right: 0))
        guard !clear.contains(CGPoint(x: clear.midX, y: frame.midY)) else { return }
        let (lowest, highest) = offsetRange(of: scrollView)
        let target = scrollView.contentOffset.y + frame.midY - clear.midY
        scrollView.contentOffset.y = min(max(target, lowest), highest)
    }

    override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard !isDrawingEnabled,
              onExplainRequested != nil,
              AIAvailabilityService().currentStatus().canOfferAsk,
              let selection = currentSelection,
              let selectedText = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selectedText.isEmpty,
              let page = selection.pages.first,
              let document = document else {
            return
        }

        let pageNumber = document.index(for: page) + 1
        let action = UIAction(title: AppStrings.AI.explainWithAI) { [weak self] _ in
            self?.onExplainRequested?(selectedText, pageNumber)
        }
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: [action]), atStartOfMenu: .standardEdit)
    }
}
