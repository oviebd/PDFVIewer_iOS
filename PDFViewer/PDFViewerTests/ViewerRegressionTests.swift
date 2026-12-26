//
//  ViewerRegressionTests.swift
//  PDFViewerTests
//
//  Hosts the real PDFKit bridge in a window to check lifetime and zoom behaviour.
//

import Combine
import PDFKit
import PencilKit
@testable import PDFViewer
import SwiftUI
import XCTest

@MainActor
final class ViewerRegressionTests: XCTestCase {
    private var window: UIWindow!
    private var pdfURL: URL!

    override func setUpWithError() throws {
        pdfURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792)).writePDF(to: pdfURL) { context in
            for _ in 0 ..< 3 { context.beginPage() }
        }
    }

    override func tearDownWithError() throws {
        window?.isHidden = true
        window = nil
        try FileManager.default.removeItem(at: pdfURL)
    }

    func test_closingViewer_releasesPDFView() throws {
        weak var pdfView: PDFView?
        try autoreleasepool {
            show(PDFKitViewActions(), width: 390)
            pdfView = try XCTUnwrap(findPDFView())
            window.rootViewController = UIViewController()
        }
        // Release is not immediate on a busy machine. A real leak still fails.
        let closed = Date()
        while pdfView != nil, Date().timeIntervalSince(closed) < 10 { spin(0.1) }
        XCTAssertNil(pdfView, "The PDF view and its display link must not outlive the screen")
    }

    func test_zoomButtons_moveInTheRightDirection_fromFitScale() throws {
        // 390pt fits below 1x (iPhone), 1000pt fits above 1x (iPad).
        for width in [390.0, 1000.0] {
            let viewModel = try makeViewerViewModel()
            show(viewModel.actions, width: width)
            let pdfView = try XCTUnwrap(findPDFView())
            let fit = pdfView.scaleFactor

            viewModel.zoomIn()
            let zoomedIn = pdfView.scaleFactor
            XCTAssertGreaterThan(zoomedIn, fit, "width \(width)")
            XCTAssertLessThan(zoomedIn / fit, 1.5, "one tap should be a small step, width \(width)")

            viewModel.zoomOut()
            XCTAssertEqual(pdfView.scaleFactor, fit, accuracy: 0.01, "width \(width)")
        }
    }

    /// A document that was never opened has page 0. It used to start wherever PDFKit had left it.
    func test_newDocument_isPlacedAtItsFirstPage() throws {
        let viewModel = try makeViewerViewModel()
        show(viewModel.actions, width: 1000)
        viewModel.jumpToPage(3)
        XCTAssertEqual(viewModel.actions.getCurrentPageNumber(), 3)
        viewModel.goToPage()
        XCTAssertEqual(viewModel.actions.getCurrentPageNumber(), 1)
    }

    func test_viewModels_areReleasedAfterClosing() throws {
        weak var viewer: PDFViewerViewModel?
        weak var annotations: AnnotationViewModel?
        weak var subscription: SubscriptionPlanViewModel?
        try autoreleasepool {
            let viewModel = try makeViewerViewModel()
            let plan = SubscriptionPlanViewModel()
            (viewer, annotations, subscription) = (viewModel, viewModel.annotationViewModel, plan)
        }
        spin(0.2)
        XCTAssertNil(viewer)
        XCTAssertNil(annotations)
        XCTAssertNil(subscription)
    }

    func test_annotations_areNotSharedBetweenFilesWithTheSameName() throws {
        let manager = PDFAnnotationManager()
        let first = URL(fileURLWithPath: "/docs/one/report.pdf")
        let second = URL(fileURLWithPath: "/docs/two/report.pdf")
        let page = PKDrawing().dataRepresentation().base64EncodedString()

        manager.loadAnnotations(from: try JSONSerialization.data(withJSONObject: ["page_0": page]), for: first)

        XCTAssertNotNil(manager.getDrawing(for: 0, pdfURL: first))
        XCTAssertNil(manager.getDrawing(for: 0, pdfURL: second))
    }

    /// PencilKit used to leave saved drawings blank about half of the time.
    func test_savedMarkup_isVisibleAfterOpening() throws {
        let points = stride(from: 20.0, through: 400, by: 10).enumerated().map {
            PKStrokePoint(location: CGPoint(x: $1, y: 230), timeOffset: Double($0) * 0.02,
                          size: CGSize(width: 18, height: 18), opacity: 1, force: 1, azimuth: 0, altitude: 1.5)
        }
        let stroke = PKStroke(ink: PKInk(.pen, color: .black), path: PKStrokePath(controlPoints: points, creationDate: Date()))
        PDFAnnotationManager().store(PKDrawing(strokes: [stroke]), for: 0, pdfURL: pdfURL)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window = UIWindow(windowScene: scene)
        window.windowLevel = .alert
        window.isHidden = false

        for round in 0 ..< 6 {
            let settings = PDFSettings()
            settings.readingMode = round % 3 == 2 ? .normal : .night
            window.rootViewController = UIHostingController(rootView: PDFKitView(
                pdfURL: pdfURL, settings: settings, mode: .constant(.noneData()), actions: PDFKitViewActions()))
            spin(0.9)
            let canvas = try XCTUnwrap(find(PageOverlayView.self) { $0.pageIndex == 0 }).canvas
            let red = redPixel(at: canvas.convert(CGPoint(x: 200, y: 230), to: window))
            // Black ink turns white on a dark page.
            XCTAssertTrue(settings.readingMode == .night ? red > 200 : red < 60, "round \(round): \(red)")
        }
    }

    /// Markup and reading position live in one record. Saving one must keep the other.
    func test_savingPositionAndMarkup_keepsBoth() throws {
        let model = PDFModelData(key: "k", bookmarkData: try pdfURL.bookmarkData(), annotationdata: nil,
                                 isFavorite: false, lastOpenedPage: 1, lastOpenTime: nil)
        let repository = SavingRepository()
        repository.saved = model
        repository.updateResult = .success(model)
        let viewModel = PDFViewerViewModel(pdfFile: model, repository: repository)
        show(viewModel.actions, width: 390)
        let url = try XCTUnwrap(viewModel.currentPDF)

        viewModel.actions.goPage(pageNumber: 3)
        viewModel.saveLastOpenedPageNumberInDb()
        PDFAnnotationManager().store(PKDrawing(), for: 2, pdfURL: url)
        viewModel.annotationViewModel.autoSaveAnnotations()
        XCTAssertNotNil(repository.saved?.annotationdata)
        XCTAssertEqual(repository.saved?.lastOpenedPage, 3, "saving markup must keep the page")

        viewModel.saveLastOpenedPageNumberInDb()
        XCTAssertNotNil(repository.saved?.annotationdata, "saving the page must keep the markup")
        viewModel.unloadPdfData()
        XCTAssertNotNil(repository.saved?.annotationdata, "closing must keep the markup")
    }

    // MARK: - Helpers

    private func makeViewerViewModel() throws -> PDFViewerViewModel {
        let model = PDFModelData(key: "k", bookmarkData: try pdfURL.bookmarkData(), annotationdata: nil,
                                 isFavorite: false, lastOpenedPage: 0, lastOpenTime: nil)
        let repository = MockPDFRepository()
        repository.updateResult = .success(model)
        return PDFViewerViewModel(pdfFile: model, repository: repository)
    }

    private func show(_ actions: PDFKitViewActions, width: CGFloat) {
        let view = PDFKitView(pdfURL: pdfURL, settings: PDFSettings(), mode: .constant(.noneData()), actions: actions)
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 800))
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        window.layoutIfNeeded()
        spin(0.5)
    }

    private func findPDFView() -> PDFView? { find(PDFView.self) }

    private func find<V: UIView>(_ type: V.Type, where isMatch: @escaping (V) -> Bool = { _ in true }) -> V? {
        func search(_ view: UIView) -> V? {
            if let view = view as? V, isMatch(view) { return view }
            return view.subviews.lazy.compactMap(search).first
        }
        return search(window)
    }

    private func redPixel(at point: CGPoint) -> UInt8 {
        let image = UIGraphicsImageRenderer(bounds: CGRect(origin: point, size: CGSize(width: 1, height: 1))).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        var pixel = [UInt8](repeating: 0, count: 4)
        CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?
            .draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return pixel[0]
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }
}

private final class SavingRepository: MockPDFRepository {
    var saved: PDFModelData?

    override func update(updatedPdfData: PDFModelData) -> AnyPublisher<PDFModelData, any Error> {
        saved = updatedPdfData
        return super.update(updatedPdfData: updatedPdfData)
    }
}
