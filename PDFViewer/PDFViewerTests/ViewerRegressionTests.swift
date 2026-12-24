//
//  ViewerRegressionTests.swift
//  PDFViewerTests
//
//  Hosts the real PDFKit bridge in a window to check lifetime and zoom behaviour.
//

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
        spin(1)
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

    private func findPDFView() -> PDFView? {
        func search(_ view: UIView) -> PDFView? {
            (view as? PDFView) ?? view.subviews.lazy.compactMap(search).first
        }
        return search(window)
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }
}
