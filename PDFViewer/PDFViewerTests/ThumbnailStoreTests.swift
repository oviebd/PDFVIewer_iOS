//
//  ThumbnailStoreTests.swift
//  PDFViewerTests
//
//  Covers the cache behind the library list, and reading progress.
//

import PDFKit
@testable import PDFViewer
import XCTest

final class ThumbnailStoreTests: XCTestCase {
    private var directory: URL!
    private var store: ThumbnailStore!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = ThumbnailStore(directory: directory.appendingPathComponent("cache"))
    }

    override func tearDownWithError() throws {
        store = nil
        try FileManager.default.removeItem(at: directory)
    }

    func test_info_survivesRelaunchWithoutTheFile() throws {
        let (url, source) = try makePDF(title: "Report", pages: 3)
        store.readInfo(for: source)
        try FileManager.default.removeItem(at: url)

        let info = try XCTUnwrap(relaunchedStore().info(for: source.id))
        XCTAssertEqual(info.title, "Report")
        XCTAssertEqual(info.pageCount, 3)
    }

    func test_readInfo_isNilForAFileThatIsNotAPDF() throws {
        let url = directory.appendingPathComponent("broken.pdf")
        try Data("not a pdf".utf8).write(to: url)
        let source = ThumbnailStore.Source(id: "broken", bookmarkData: try url.bookmarkData())
        XCTAssertNil(store.readInfo(for: source))
        XCTAssertNil(store.info(for: source.id))
    }

    func test_cover_isDrawnAtLeastAsLargeAsItIsShown() async throws {
        let (_, source) = try makePDF()
        for width in [168.0, 340.0, 510.0] {
            let loaded = await store.cover(for: source, pixelWidth: width)
            let image = try XCTUnwrap(loaded?.image)
            let pixels = try XCTUnwrap(image.cgImage)
            XCTAssertGreaterThanOrEqual(CGFloat(pixels.width), width)
            XCTAssertEqual(Double(pixels.width) / Double(pixels.height), 0.8, accuracy: 0.01)
        }
    }

    func test_changedFile_getsNewDetailsAndCover() async throws {
        let (url, source) = try makePDF(title: "Old", pages: 1, color: .red)
        store.readInfo(for: source)
        _ = await store.cover(for: source, pixelWidth: 100)

        try writePDF(to: url, title: "New", pages: 5, color: .blue)
        let relaunched = relaunchedStore()
        let loaded = await relaunched.cover(for: source, pixelWidth: 100)

        XCTAssertEqual(relaunched.info(for: source.id)?.title, "New")
        XCTAssertEqual(relaunched.info(for: source.id)?.pageCount, 5)
        let color = try averageColor(of: XCTUnwrap(loaded?.image))
        XCTAssertGreaterThan(color.blue, color.red)
    }

    func test_missingFile_keepsItsCover() async throws {
        let (url, source) = try makePDF()
        store.readInfo(for: source)
        _ = await store.cover(for: source, pixelWidth: 500)
        try FileManager.default.removeItem(at: url)

        let cover = await relaunchedStore().cover(for: source, pixelWidth: 100)
        XCTAssertEqual(cover?.isMissing, true)
        XCTAssertNotNil(cover?.image)
    }

    func test_remove_forgetsTheDocument() async throws {
        let (_, source) = try makePDF()
        store.readInfo(for: source)
        _ = await store.cover(for: source, pixelWidth: 100)
        store.remove(source.id)

        XCTAssertNil(store.info(for: source.id))
        XCTAssertNil(store.coverInMemory(for: source.id))
        let left = try FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("cache").path)
        XCTAssertEqual(left, [])
    }

    func test_cancelledLoad_returnsInsteadOfHanging() async throws {
        let (_, source) = try makePDF()
        let tasks = (0 ..< 20).map { _ in
            let task = Task { await store.cover(for: source, pixelWidth: 1000) }
            task.cancel()
            return task
        }
        for task in tasks { _ = await task.value }
    }

    func test_cover_showsTheTopOfARotatedPage() throws {
        // Red in the top left corner of the page as stored; rotating by 90 moves it to the top right.
        let (url, _) = try makePDF(color: .white) { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 306, height: 396))
        }
        let page = try XCTUnwrap(PDFDocument(url: url)?.page(at: 0))
        let upright = try XCTUnwrap(ThumbnailStore.draw(page, pixelWidth: 180))
        XCTAssertTrue(try isRed(upright, x: 0.1, y: 0.1))
        XCTAssertFalse(try isRed(upright, x: 0.9, y: 0.1))

        page.rotation = 90
        let rotated = try XCTUnwrap(ThumbnailStore.draw(page, pixelWidth: 180))
        XCTAssertFalse(try isRed(rotated, x: 0.1, y: 0.1))
        XCTAssertTrue(try isRed(rotated, x: 0.9, y: 0.1))
    }

    func test_readingProgress() throws {
        let (url, _) = try makePDF(pages: 4)
        func progress(page: Int, opened: Date?) throws -> Double? {
            PDFModelData(key: "k", bookmarkData: try url.bookmarkData(), annotationdata: nil, isFavorite: false,
                         lastOpenedPage: page, lastOpenTime: opened).readingProgress
        }
        XCTAssertNil(try progress(page: 0, opened: nil))
        XCTAssertEqual(try progress(page: 0, opened: Date()), 0.25)
        XCTAssertEqual(try progress(page: 2, opened: Date()), 0.5)
        XCTAssertEqual(try progress(page: 9, opened: Date()), 1)
    }

    // MARK: - Helpers

    private func relaunchedStore() -> ThumbnailStore {
        ThumbnailStore(directory: directory.appendingPathComponent("cache"))
    }

    private func makePDF(title: String = "Title", pages: Int = 1, color: UIColor = .green,
                         draw: (UIGraphicsPDFRendererContext) -> Void = { _ in }) throws -> (URL, ThumbnailStore.Source) {
        let url = directory.appendingPathComponent("\(UUID().uuidString).pdf")
        try writePDF(to: url, title: title, pages: pages, color: color, draw: draw)
        let bookmark = try url.bookmarkData()
        return (url, ThumbnailStore.Source(id: ThumbnailStore.id(key: "k", bookmarkData: bookmark), bookmarkData: bookmark))
    }

    private func writePDF(to url: URL, title: String, pages: Int, color: UIColor,
                          draw: (UIGraphicsPDFRendererContext) -> Void = { _ in }) throws {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: title]
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        // In place, as when another app saves over the file.
        let data = UIGraphicsPDFRenderer(bounds: bounds, format: format).pdfData { context in
            for _ in 0 ..< pages {
                context.beginPage()
                color.setFill()
                context.fill(bounds)
                draw(context)
            }
        }
        try data.write(to: url)
    }

    private func isRed(_ image: UIImage, x: Double, y: Double) throws -> Bool {
        let source = try XCTUnwrap(image.cgImage)
        let spot = CGRect(x: x * Double(source.width), y: y * Double(source.height), width: 2, height: 2)
        let color = try averageColor(of: UIImage(cgImage: XCTUnwrap(source.cropping(to: spot))))
        return color.red > 200 && color.blue < 80
    }

    private func averageColor(of image: UIImage) throws -> (red: UInt8, blue: UInt8) {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(try XCTUnwrap(image.cgImage), in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (pixel[0], pixel[2])
    }
}
