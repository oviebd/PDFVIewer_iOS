//
//  ReaderTests.swift
//  PDFViewerTests
//
//  Page colors, drawings, undo, search and the table of contents.
//

import PDFKit
import PencilKit
import SwiftUI
@testable import PDFViewer
import XCTest

@MainActor
final class ReaderTests: XCTestCase {
    private var url: URL!

    override func setUpWithError() throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Page colors

    func test_nightPage_isDark_withLightText_andKeepsPhotos() throws {
        try writePDF { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
            self.photo(.green).draw(in: CGRect(x: 100, y: 100, width: 100, height: 100))
        }
        let pixels = try render(.night)
        assertColor(pixels(300, 300), ReadingMode.night.paper, "paper")
        assertColor(pixels(50, 50), ReadingMode.night.ink, "text")
        let photo = pixels(150, 150)
        XCTAssertGreaterThan(photo.green, 0.6, "photos keep their colors")
        XCTAssertLessThan(photo.red, 0.2)
    }

    func test_nightPage_keepsTheHueOfColoredText() throws {
        try writePDF { context in
            UIColor(red: 0.7, green: 0, blue: 0, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        }
        let red = try render(.night)(50, 50)
        XCTAssertGreaterThan(red.red, red.green + 0.1)
        XCTAssertGreaterThan(red.red, red.blue + 0.1)
    }

    func test_scannedPage_turnsDark() throws {
        try writePDF { _ in self.photo(.white).draw(in: CGRect(x: 0, y: 0, width: 400, height: 400)) }
        assertColor(try render(.night)(200, 200), ReadingMode.night.paper, "a scan is a page, not a photo")
    }

    func test_sepiaTintsThePaper_andWhiteLeavesItAlone() throws {
        try writePDF { _ in }
        assertColor(try render(.sepia)(200, 200), ReadingMode.sepia.paper, "sepia")
        assertColor(try render(.normal)(200, 200), .white, "white")
    }

    // MARK: - Drawings

    func test_drawingLayer_matchesThePage() {
        let media = CGRect(x: 0, y: 0, width: 600, height: 800)
        XCTAssertEqual(PageOverlayView.mediaFrame(media: media, visible: media, rotation: 0, in: CGSize(width: 300, height: 400)),
                       CGRect(x: 0, y: 0, width: 300, height: 400))
        // A page cropped by 50 on every side: the canvas hangs over the edges.
        XCTAssertEqual(PageOverlayView.mediaFrame(media: media, visible: media.insetBy(dx: 50, dy: 50), rotation: 0,
                                                  in: CGSize(width: 500, height: 700)),
                       CGRect(x: -50, y: -50, width: 600, height: 800))
        XCTAssertEqual(PageOverlayView.mediaFrame(media: media, visible: media, rotation: 90, in: CGSize(width: 800, height: 600)),
                       CGRect(x: 0, y: 0, width: 800, height: 600))
    }

    func test_undo_goesAcrossPages_andOneGestureIsOneStep() {
        var history = MarkupHistory()
        history.beginGesture()
        history.record(page: 0, before: drawing(0), after: drawing(1))
        history.beginGesture()
        history.record(page: 5, before: drawing(0), after: drawing(1))
        history.record(page: 5, before: drawing(1), after: drawing(2))

        XCTAssertEqual(history.undo()?.page, 5)
        let first = history.undo()
        XCTAssertEqual(first?.page, 0)
        XCTAssertEqual(first?.before.strokes.count, 0)
        XCTAssertFalse(history.canUndo)
        XCTAssertEqual(history.redo()?.page, 0)
        XCTAssertEqual(history.redo()?.after.strokes.count, 2)
        XCTAssertFalse(history.canRedo)
    }

    func test_newStroke_dropsRedo() {
        var history = MarkupHistory()
        history.beginGesture()
        history.record(page: 0, before: drawing(0), after: drawing(1))
        _ = history.undo()
        history.beginGesture()
        history.record(page: 0, before: drawing(0), after: drawing(1))
        XCTAssertFalse(history.canRedo)
    }

    func test_whoDraws() {
        XCTAssertTrue(MarkupInput.automatic.fingersDraw(isPad: true, pencilSeen: false))
        XCTAssertFalse(MarkupInput.automatic.fingersDraw(isPad: true, pencilSeen: true))
        XCTAssertFalse(MarkupInput.pencilOnly.fingersDraw(isPad: true, pencilSeen: false))
        XCTAssertTrue(MarkupInput.fingersDraw.fingersDraw(isPad: true, pencilSeen: true))
        XCTAssertTrue(MarkupInput.pencilOnly.fingersDraw(isPad: false, pencilSeen: true), "iPhone has no Pencil")
    }

    func test_toolsRememberTheirOwnStyle() throws {
        let name = "ReaderTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let tools = DrawingToolManager(defaults: defaults)
        tools.set(color: .pink, for: .pen)
        tools.set(width: 7, for: .pen)
        tools.set(color: .green, for: .highlighter)
        tools.use(.pen)
        tools.use(.eraser)

        let next = DrawingToolManager(defaults: defaults)
        XCTAssertEqual(next.color(for: .pen), .pink)
        XCTAssertEqual(next.setting(for: .pen).lineWidth, 7)
        XCTAssertEqual(next.color(for: .highlighter), .green)
        XCTAssertEqual(next.lastTool, .pen, "the eraser is never the tool to start with")
    }

    func test_exportedCopy_containsTheDrawing() throws {
        try writePDF { _ in }
        let copy = try XCTUnwrap(PDFAnnotationManager().exportFlattenedPDF(
            pdfDocument: XCTUnwrap(PDFDocument(url: url)), drawings: [0: drawing(1).dataRepresentation()], originalURL: url))
        defer { try? FileManager.default.removeItem(at: copy) }
        let pixels = try render(.normal, url: copy)
        XCTAssertLessThan(pixels(100, 100).red, 0.5, "the black stroke is on the page")
        XCTAssertGreaterThan(pixels(300, 300).red, 0.95)
    }

    // MARK: - Moving around

    func test_scrubber_reachesBothEnds() {
        XCTAssertEqual(PageScrubber.page(at: -20, width: 300, count: 1078), 1)
        XCTAssertEqual(PageScrubber.page(at: 150, width: 300, count: 101), 51)
        XCTAssertEqual(PageScrubber.page(at: 900, width: 300, count: 1078), 1078)
        XCTAssertEqual(PageScrubber.page(at: 10, width: 300, count: 1), 1)
    }

    func test_outline_listsChaptersAndSections() throws {
        // A new document: PDFKit drops the outline when it saves one it has loaded.
        let document = PDFDocument()
        for index in 0 ..< 4 { document.insert(PDFPage(), at: index) }
        let root = PDFOutline()
        func add(_ title: String, page: Int, to parent: PDFOutline) throws -> PDFOutline {
            let item = PDFOutline()
            item.label = title
            item.destination = PDFDestination(page: try XCTUnwrap(document.page(at: page - 1)), at: .zero)
            parent.insertChild(item, at: parent.numberOfChildren)
            return item
        }
        _ = try add("One", page: 1, to: root)
        let two = try add("Two", page: 2, to: root)
        _ = try add("Two and a half", page: 3, to: two)
        document.outlineRoot = root
        XCTAssertTrue(document.write(to: url))

        let entries = OutlineEntry.read(from: url)
        XCTAssertEqual(entries.map(\.title), ["One", "Two", "Two and a half"])
        XCTAssertEqual(entries.map(\.page), [1, 2, 3])
        XCTAssertEqual(entries.map(\.chapter), [0, 1, 1])
    }

    func test_reopening_landsOnTheSamePage() throws {
        try writePDF(pages: 60) { _ in }
        let actions = PDFKitViewActions()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
        let insets = UIEdgeInsets(top: 60, left: 0, bottom: 100, right: 0)
        window.rootViewController = UIHostingController(rootView: PDFKitView(
            pdfURL: url, settings: PDFSettings(), mode: .constant(.noneData()), actions: actions, controlInsets: insets))
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        actions.goPage(pageNumber: 41)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertEqual(actions.getCurrentPageNumber(), 41)

        // Turning the device or opening a panel must not lose the place either.
        window.frame.size = CGSize(width: 800, height: 390)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        XCTAssertEqual(actions.getCurrentPageNumber(), 41)
        actions.zoom(by: 1.5)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertEqual(try XCTUnwrap(actions.getCurrentPageNumber()), 41, accuracy: 1)
    }

    /// The space for the status bar is only known after the page is first placed.
    func test_lastPage_staysCurrent_whenTheScreenEdgesArriveLater() throws {
        try writePDF(pages: 40) { _ in }
        let (view, screen, window) = try open(pageCount: 40, mode: .singlePageContinuous, insets: UIEdgeInsets(top: 60, left: 0, bottom: 104, right: 0))
        defer { window.isHidden = true }
        let last = try XCTUnwrap(view.document?.page(at: 39))

        view.show(last)
        for step in [0.3, 0.8, 0.5, 1] {
            screen.additionalSafeAreaInsets = UIEdgeInsets(top: 62 * step, left: 0, bottom: 34 * step, right: 0)
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        wait()

        XCTAssertEqual(view.document?.index(for: try XCTUnwrap(view.readingPage)), 39)
        // As high as it can go: right under the top controls, or resting on the bottom ones.
        let frame = view.convert(last.bounds(for: .cropBox), from: last)
        let resting = view.bounds.height - 104 - view.safeAreaInsets.bottom - frame.height
        XCTAssertEqual(frame.minY, max(60 + view.safeAreaInsets.top, resting), accuracy: 12)
    }

    func test_turnedPage_fitsBetweenTheControls() throws {
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).writePDF(to: url) { context in
            for _ in 0 ..< 3 { context.beginPage() }
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let settings = PDFSettings(readingMode: .normal, turnsPages: true)
        window.rootViewController = UIHostingController(rootView: PDFKitView(
            pdfURL: url, settings: settings, mode: .constant(.noneData()), actions: PDFKitViewActions(),
            controlInsets: UIEdgeInsets(top: 78, left: 16, bottom: 56, right: 16)).ignoresSafeArea())
        window.isHidden = false
        defer { window.isHidden = true }
        wait()
        let pdfView = try XCTUnwrap(find(in: window))
        let page = try XCTUnwrap(pdfView.currentPage)
        XCTAssertTrue(pdfView.isFitted)

        let frame = pdfView.convert(pdfView.convert(page.bounds(for: .cropBox), from: page), to: window)
        XCTAssertGreaterThanOrEqual(frame.minY, 78 + window.safeAreaInsets.top - 1)
        XCTAssertLessThanOrEqual(frame.maxY, window.bounds.height - 56 - window.safeAreaInsets.bottom + 1)
        XCTAssertGreaterThan(frame.height, 200)
    }

    func test_pagesOfDifferentWidths_fitTheUsualOne_andAreCentered() throws {
        let widths: [CGFloat] = [300, 500, 500, 900, 500, 500]
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 500, height: 700)).writePDF(to: url) { context in
            for width in widths { context.beginPage(withBounds: CGRect(x: 0, y: 0, width: width, height: 700), pageInfo: [:]) }
        }
        let (view, _, window) = try open(pageCount: 6, mode: .singlePageContinuous, insets: .zero)
        defer { window.isHidden = true }
        for number in [0, 1, 4] {
            let page = try XCTUnwrap(view.document?.page(at: number))
            view.show(page)
            wait()
            let frame = view.convert(page.bounds(for: .cropBox), from: page)
            XCTAssertEqual(frame.midX, view.bounds.midX, accuracy: 2, "Page \(number + 1)")
            XCTAssertEqual(frame.width, min(view.bounds.width, 860) * widths[number] / 500, accuracy: 3, "Page \(number + 1)")
        }
    }

    func test_changingPageColor_isQuickInALongBook() throws {
        try writePDF(pages: 1100) { _ in }
        let settings = PDFSettings()
        let actions = PDFKitViewActions()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        window.rootViewController = UIHostingController(rootView: PDFKitView(
            pdfURL: url, settings: settings, mode: .constant(.noneData()), actions: actions))
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        actions.goPage(pageNumber: 500)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))

        let start = Date()
        settings.readingMode = .night
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        let duration = Date().timeIntervalSince(start)
        print("PAGECOLOR \(duration)")
        XCTAssertLessThan(duration, 0.6)
        XCTAssertEqual(actions.getCurrentPageNumber(), 500)
    }

    func test_exactSearch_findsEveryMatchOnAPage() async throws {
        try writePDF(pages: 2) { _ in
            ("Locality matters. Good locality is fast." as NSString)
                .draw(at: CGPoint(x: 20, y: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 14)])
        }
        let results = try await SearchService(document: FakeDocument([]), url: url).search("locality").exact
        XCTAssertEqual(results.map(\.pageNumber), [1, 1, 2, 2])
        XCTAssertEqual(results.map(\.occurrence), [0, 1, 0, 1])
        XCTAssertTrue(results[0].snippet.contains("matters"))
    }

    // MARK: - Helpers

    private func open(pageCount: Int, mode: PDFDisplayMode, insets: UIEdgeInsets) throws -> (SelectablePDFView, UIViewController, UIWindow) {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let screen = UIViewController()
        let view = SelectablePDFView(frame: window.bounds)
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        screen.view.addSubview(view)
        window.rootViewController = screen
        window.isHidden = false
        view.displayMode = mode
        view.document = try XCTUnwrap(ReaderDocument(url: url))
        XCTAssertEqual(view.document?.pageCount, pageCount)
        view.controlInsets = insets
        window.layoutIfNeeded()
        wait()
        return (view, screen, window)
    }

    private func find(in view: UIView) -> SelectablePDFView? {
        if let view = view as? SelectablePDFView { return view }
        return view.subviews.lazy.compactMap { self.find(in: $0) }.first
    }

    private func wait() { RunLoop.main.run(until: Date().addingTimeInterval(0.4)) }

    private func writePDF(pages: Int = 1, _ draw: @escaping (UIGraphicsPDFRendererContext) -> Void) throws {
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 400, height: 400)).writePDF(to: url) { context in
            for _ in 0 ..< pages {
                context.beginPage()
                draw(context)
            }
        }
    }

    private func photo(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 50, height: 50)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 50, height: 50))
        }
    }

    private func drawing(_ strokes: Int) -> PKDrawing {
        let points = stride(from: 50.0, through: 150, by: 5).map {
            PKStrokePoint(location: CGPoint(x: $0, y: 100), timeOffset: 0, size: CGSize(width: 12, height: 12),
                          opacity: 1, force: 1, azimuth: 0, altitude: .pi / 2)
        }
        let path = PKStrokePath(controlPoints: points, creationDate: Date(timeIntervalSince1970: 0))
        return PKDrawing(strokes: (0 ..< strokes).map { _ in PKStroke(ink: PKInk(.pen, color: .black), path: path) })
    }

    private typealias Pixel = (red: CGFloat, green: CGFloat, blue: CGFloat)

    /// Draws the first page the way the reader does. Points count from the top left.
    private func render(_ mode: ReadingMode, url: URL? = nil) throws -> (Int, Int) -> Pixel {
        let document = try XCTUnwrap(ReaderDocument(url: url ?? self.url))
        document.readingMode = mode
        let page = try XCTUnwrap(document.page(at: 0))
        XCTAssertTrue(page is ReaderPage)
        var data = [UInt8](repeating: 0, count: 400 * 400 * 4)
        try data.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 400, height: 400, bitsPerComponent: 8, bytesPerRow: 1600,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(UIColor.white.cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
            page.draw(with: .cropBox, to: context)
        }
        return { x, y in
            let start = (y * 400 + x) * 4
            return (CGFloat(data[start]) / 255, CGFloat(data[start + 1]) / 255, CGFloat(data[start + 2]) / 255)
        }
    }

    private func assertColor(_ pixel: Pixel, _ color: UIColor, _ what: String, line: UInt = #line) {
        var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        XCTAssertEqual(pixel.red, red, accuracy: 0.03, what, line: line)
        XCTAssertEqual(pixel.green, green, accuracy: 0.03, what, line: line)
        XCTAssertEqual(pixel.blue, blue, accuracy: 0.03, what, line: line)
    }
}
