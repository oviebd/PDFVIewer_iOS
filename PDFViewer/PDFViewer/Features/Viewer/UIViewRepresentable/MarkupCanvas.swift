//
//  MarkupCanvas.swift
//  PDFViewer
//
//  The drawing layer on top of one page. It lives inside the PDF's own scroll view, so it
//  moves with the page and leaves scrolling to PDFKit.
//

import PDFKit
import PencilKit

final class MarkupCanvasView: PKCanvasView {
    /// Undo is kept per document, not per page. See `MarkupHistory`.
    override var undoManager: UndoManager? { nil }
}

/// Fills the page. The canvas inside keeps the coordinates drawings have always been saved
/// in: the page's media box, unscaled.
final class PageOverlayView: UIView {
    let canvas = MarkupCanvasView()
    let pageIndex: Int
    private let page: PDFPage
    private let box: PDFDisplayBox

    init(page: PDFPage, pageIndex: Int, box: PDFDisplayBox) {
        self.page = page
        self.pageIndex = pageIndex
        self.box = box
        super.init(frame: .zero)
        clipsToBounds = true
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.contentInsetAdjustmentBehavior = .never
        addSubview(canvas)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// PencilKit often leaves a drawing blank that was set before the canvas was on screen.
    /// Setting it again on the next turn of the run loop always shows it.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in self?.redraw() }
    }

    private func redraw() {
        let (drawing, delegate) = (canvas.drawing, canvas.delegate)
        canvas.delegate = nil
        canvas.drawing = PKDrawing()
        canvas.drawing = drawing
        canvas.delegate = delegate
    }

    func adapt(to mode: ReadingMode) {
        // PencilKit lightens dark ink in dark mode. That has to follow the page, not the app:
        // black ink on a white page must stay black at night.
        canvas.overrideUserInterfaceStyle = mode == .night ? .dark : .light
        // Ink sinks into the page, so the text under a highlight stays readable.
        layer.compositingFilter = mode == .night ? "lightenBlendMode" : "multiplyBlendMode"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let media = page.bounds(for: .mediaBox)
        let frame = Self.mediaFrame(media: media, visible: page.bounds(for: box), rotation: page.rotation, in: bounds.size)
        guard media.width > 0, media.height > 0, frame.width > 0 else { return }
        canvas.transform = .identity
        canvas.bounds = CGRect(origin: .zero, size: media.size)
        canvas.contentSize = media.size // or PencilKit can leave parts blank
        canvas.center = CGPoint(x: frame.midX, y: frame.midY)
        canvas.transform = CGAffineTransform(scaleX: frame.width / media.width, y: frame.height / media.height)
    }

    /// Where the media box ends up when the visible box fills `size`, with y pointing down.
    static func mediaFrame(media: CGRect, visible: CGRect, rotation: Int, in size: CGSize) -> CGRect {
        let turned: (CGPoint) -> CGPoint = { point in
            switch ((rotation % 360) + 360) % 360 {
            case 90: return CGPoint(x: point.y - visible.minY, y: point.x - visible.minX)
            case 180: return CGPoint(x: visible.maxX - point.x, y: point.y - visible.minY)
            case 270: return CGPoint(x: visible.maxY - point.y, y: visible.maxX - point.x)
            default: return CGPoint(x: point.x - visible.minX, y: visible.maxY - point.y)
            }
        }
        let (a, b) = (turned(CGPoint(x: media.minX, y: media.minY)), turned(CGPoint(x: media.maxX, y: media.maxY)))
        let shownWidth = rotation % 180 == 0 ? visible.width : visible.height
        guard shownWidth > 0 else { return .zero }
        let scale = size.width / shownWidth
        return CGRect(x: min(a.x, b.x) * scale, y: min(a.y, b.y) * scale,
                      width: abs(a.x - b.x) * scale, height: abs(a.y - b.y) * scale)
    }
}

/// Undo for the whole document. PencilKit's own undo belongs to a canvas, and a canvas is
/// thrown away as soon as its page scrolls off screen.
struct MarkupHistory {
    struct Step {
        let page: Int
        let before: PKDrawing
        var after: PKDrawing
        fileprivate let gesture: Int
    }

    private var done: [Step] = []
    private var undone: [Step] = []
    private var gesture = 0

    var canUndo: Bool { !done.isEmpty }
    var canRedo: Bool { !undone.isEmpty }

    /// Call when a finger or Pencil touches down. Everything it changes is one step.
    mutating func beginGesture() { gesture += 1 }

    mutating func record(page: Int, before: PKDrawing, after: PKDrawing) {
        undone = []
        if let last = done.last, last.gesture == gesture, last.page == page {
            done[done.count - 1].after = after
        } else {
            done.append(Step(page: page, before: before, after: after, gesture: gesture))
            if done.count > 100 { done.removeFirst() }
        }
    }

    mutating func undo() -> Step? {
        guard let step = done.popLast() else { return nil }
        undone.append(step)
        return step
    }

    mutating func redo() -> Step? {
        guard let step = undone.popLast() else { return nil }
        done.append(step)
        return step
    }
}

/// Decides whether fingers draw or scroll while a tool is selected.
enum MarkupInput: String, CaseIterable, Identifiable {
    /// Fingers draw until a Pencil has been used on this device.
    case automatic
    case pencilOnly
    case fingersDraw

    static let storageKey = "markupInput"
    private static let pencilSeenKey = "markupPencilSeen"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return AppStrings.Markup.inputAutomatic
        case .pencilOnly: return AppStrings.Markup.inputPencilOnly
        case .fingersDraw: return AppStrings.Markup.inputFingersDraw
        }
    }

    static var saved: MarkupInput {
        MarkupInput(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .automatic
    }

    static var pencilSeen: Bool {
        get { UserDefaults.standard.bool(forKey: pencilSeenKey) }
        set { UserDefaults.standard.set(newValue, forKey: pencilSeenKey) }
    }

    func fingersDraw(isPad: Bool, pencilSeen: Bool) -> Bool {
        guard isPad else { return true } // no Pencil on iPhone
        switch self {
        case .automatic: return !pencilSeen
        case .pencilOnly: return false
        case .fingersDraw: return true
        }
    }
}

/// Notices the first Pencil touch without taking part in any gesture.
final class PencilDetector: UIGestureRecognizer {
    private let onPencil: () -> Void

    init(onPencil: @escaping () -> Void) {
        self.onPencil = onPencil
        super.init(target: nil, action: nil)
        allowedTouchTypes = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
        cancelsTouchesInView = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onPencil()
        state = .failed
    }
}
