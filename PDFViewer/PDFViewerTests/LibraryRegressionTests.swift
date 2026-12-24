//
//  LibraryRegressionTests.swift
//  PDFViewerTests
//
//  Covers library, folder and import behaviour against a real (temporary) store.
//

import Combine
import PDFKit
@testable import PDFViewer
import XCTest

final class LibraryRegressionTests: XCTestCase {
    private var directory: URL!
    private var store: PDFLocalDataStore!
    private var repository: PDFLocalRepositoryImpl!
    private var viewModel: PDFListViewModel!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        store = try PDFLocalDataStore(storeURL: directory.appendingPathComponent("test.sqlite"))
        repository = PDFLocalRepositoryImpl(store: store)
        viewModel = PDFListViewModel(repository: repository)
    }

    override func tearDownWithError() throws {
        viewModel = nil
        repository = nil
        store = nil
        try FileManager.default.removeItem(at: directory)
    }

    // MARK: - Folders

    func test_deleteSelectedFolder_showsAllDocuments() throws {
        let folder = try seed(keys: ["a", "b"], folderKeys: ["a"])
        viewModel.selectFolder(folder)
        XCTAssertEqual(viewModel.visiblePdfModels.map(\.key), ["a"])

        viewModel.deleteFolder(folder)

        waitUntil { self.viewModel.folders.isEmpty }
        XCTAssertEqual(viewModel.currentSelection, .all)
        XCTAssertEqual(Set(viewModel.visiblePdfModels.map(\.key)), ["a", "b"])
    }

    func test_movingDocumentsOutOfOpenFolder_oneAfterAnother_updatesVisibleList() throws {
        let folder = try seed(keys: ["a", "b"], folderKeys: ["a", "b"])
        viewModel.selectFolder(folder)

        for key in ["a", "b"] {
            let pdf = try XCTUnwrap(viewModel.allPdfModels.first { $0.key == key })
            let folderBeforeReload = viewModel.folders.first
            viewModel.movePDF(pdf, to: nil)
            waitUntil { self.viewModel.folders.first !== folderBeforeReload }
            XCTAssertFalse(viewModel.visiblePdfModels.contains(pdf), "\(key) should leave the open folder")
        }
    }

    func test_deletingDocument_removesItFromFolder() throws {
        try seed(keys: ["a", "b"], folderKeys: ["a", "b"])

        viewModel.deletePdfs(viewModel.allPdfModels.filter { $0.key == "a" })

        waitUntil { self.viewModel.allPdfModels.count == 1 }
        waitUntil { self.viewModel.folders.first?.pdfIds == ["b"] }
        XCTAssertEqual(viewModel.folders.first?.pdfIds, ["b"])
    }

    // MARK: - Import

    func test_cancelledImport_stillReportsDocumentsAlreadySaved() throws {
        let items = try (0 ..< 4).map { index in
            BookmarkDataClass(data: try makePDF(named: "\(index).pdf").bookmarkData(), key: "\(index)")
        }
        let sut = PDFImportViewModel(bookmarkDatas: items, repository: repository, existingKeys: [])
        var reported: [String] = []
        sut.onCompletion = { reported += $0.map(\.key) }

        sut.startImport()
        waitUntil { sut.successCount >= 1 }
        sut.cancelImport()
        settle()

        let saved = try value(of: repository.retrieve()).map(\.key)
        XCTAssertLessThan(saved.count, items.count)
        XCTAssertEqual(Set(reported), Set(saved))
        XCTAssertEqual(reported.count, saved.count)
    }

    func test_import_rejectsFileThatIsNotAPDF() throws {
        let url = directory.appendingPathComponent("broken.pdf")
        try Data("not a pdf".utf8).write(to: url)
        let sut = PDFImportViewModel(bookmarkDatas: [BookmarkDataClass(data: try url.bookmarkData(), key: "x")],
                                     repository: repository, existingKeys: [])
        sut.startImport()
        waitUntil { sut.isCompleted }

        XCTAssertEqual(sut.successCount, 0)
        XCTAssertTrue(try value(of: repository.retrieve()).isEmpty)
    }

    // MARK: - Favorites

    func test_togglingFavorite_doesNotOverwriteNewerAnnotations() throws {
        try seed(keys: ["a"], folderKeys: [])
        let openInViewer = try XCTUnwrap(viewModel.allPdfModels.first)

        toggleFavorite()
        // The viewer keeps drawing into the object it was opened with.
        openInViewer.annotationdata = Data([9])
        _ = try value(of: repository.update(updatedPdfData: openInViewer))
        toggleFavorite()

        let saved = try XCTUnwrap(value(of: store.retrieve()).first)
        XCTAssertEqual(saved.annotationdata, Data([9]))
        XCTAssertFalse(saved.isFavourite)
    }

    private func toggleFavorite() {
        viewModel.toggleFavorite(for: viewModel.allPdfModels[0])
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    // MARK: - Titles

    func test_blankTitleMetadata_fallsBackToFileName() throws {
        let url = try makePDF(named: "report.pdf", title: "  ")
        let model = PDFModelData(key: "k", bookmarkData: try url.bookmarkData(), annotationdata: nil,
                                 isFavorite: false, lastOpenedPage: 0, lastOpenTime: nil)
        XCTAssertEqual(model.title, "report.pdf")
    }

    // MARK: - Store

    func test_update_isPersistedEvenWhenSubscriberGoesAwayImmediately() throws {
        try seed(keys: ["a"], folderKeys: [])

        for page in 1 ... 25 {
            let model = PDFCoreDataModel(key: "a", bookmarkData: Data([1]), annotationdata: Data([UInt8(page)]),
                                         isFavourite: false, lastOpenPage: page, lastOpenTime: nil)
            // Same lifetime as a viewer that is closed right after asking for a save.
            store.update(updatedData: model).sink(receiveCompletion: { _ in }, receiveValue: { _ in }).cancel()

            let saved = try XCTUnwrap(value(of: store.retrieve()).first)
            XCTAssertEqual(saved.lastOpenedPage, page)
            XCTAssertEqual(saved.annotationdata, Data([UInt8(page)]))
        }
    }

    func test_rejectedInsert_doesNotBlockLaterSaves() throws {
        // bookmarkData is a required column, so this row is refused.
        XCTAssertFalse(try value(of: repository.insert(pdfDatas: [createPDFModelData(key: "invalid")])))

        let valid = createPDFModelData(key: "valid", bookmarkData: Data([1]))
        XCTAssertTrue(try value(of: repository.insert(pdfDatas: [valid])))
        XCTAssertEqual(try value(of: store.retrieve()).map(\.key), ["valid"])
    }

    // MARK: - Helpers

    @discardableResult
    private func seed(keys: [String], folderKeys: [String]) throws -> FolderModelData {
        let models = keys.map { createPDFModelData(key: $0, bookmarkData: Data([1])) }
        XCTAssertTrue(try value(of: repository.insert(pdfDatas: models)))
        let folder = FolderModelData(title: "Folder", pdfIds: folderKeys)
        XCTAssertTrue(try value(of: repository.insertFolders(folders: [folder])))

        viewModel.onViewAppear()
        viewModel.loadFolders()
        waitUntil { self.viewModel.allPdfModels.count == keys.count && self.viewModel.folders.count == 1 }
        return try XCTUnwrap(viewModel.folders.first)
    }

    private func makePDF(named name: String, title: String? = nil) throws -> URL {
        let url = directory.appendingPathComponent(name)
        let format = UIGraphicsPDFRendererFormat()
        if let title { format.documentInfo = [kCGPDFContextTitle as String: title] }
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 300), format: format)
            .writePDF(to: url) { $0.beginPage() }
        return url
    }

    private func value<T>(of publisher: AnyPublisher<T, Error>) throws -> T {
        var result: Result<T, Error>?
        let done = expectation(description: "publisher finished")
        let subscription = publisher.sink(receiveCompletion: { completion in
            if case let .failure(error) = completion { result = .failure(error) }
            done.fulfill()
        }, receiveValue: { result = .success($0) })
        wait(for: [done], timeout: 5)
        subscription.cancel()
        return try XCTUnwrap(result).get()
    }

    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(5)
        while !condition(), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        XCTAssertTrue(condition(), "Condition not met in time", file: file, line: line)
    }

    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(1))
    }
}
