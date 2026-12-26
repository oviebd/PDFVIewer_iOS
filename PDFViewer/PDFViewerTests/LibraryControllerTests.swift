//
//  LibraryControllerTests.swift
//  PDFViewerTests
//
//  Sorting, folders, dropped files and missing files in the rebuilt library.
//

import Combine
import PDFKit
@testable import PDFViewer
import SwiftUI
import XCTest

@MainActor
final class LibraryControllerTests: XCTestCase {
    private var directory: URL!
    private var repository: PDFLocalRepositoryImpl!
    private var library: PDFListViewModel!
    private var controller: LibraryController!
    private var savedSortOrder: Any?

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        savedSortOrder = UserDefaults.standard.object(forKey: LibrarySortOrder.storageKey)
        UserDefaults.standard.removeObject(forKey: LibrarySortOrder.storageKey)

        repository = PDFLocalRepositoryImpl(store: try PDFLocalDataStore(storeURL: directory.appendingPathComponent("db.sqlite")))
        library = PDFListViewModel(repository: repository)
        controller = LibraryController(library: library, plan: SubscriptionPlanViewModel(),
                                       cloud: CloudSyncViewModel(coordinator: .makeDefault()))
    }

    override func tearDownWithError() throws {
        controller = nil
        library = nil
        repository = nil
        UserDefaults.standard.set(savedSortOrder, forKey: LibrarySortOrder.storageKey)
        try FileManager.default.removeItem(at: directory)
    }

    // MARK: - Drawing

    /// The library keeps the same document object, and SwiftUI skips views that look unchanged.
    func test_cardsAreDrawnAgain_whenADocumentChanges() throws {
        let pdf = PDFModelData(key: "k", bookmarkData: try makePDF("Book").bookmarkData(), annotationdata: nil,
                               isFavorite: false, lastOpenedPage: 1, lastOpenTime: Date())
        pdf.totalPageCount = 10
        let host = UIHostingController(rootView: Cards(pdf: pdf, turn: 0))
        // A window without a scene is never drawn.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer { window.isHidden = true }

        func picture(turn: Int) -> Data? {
            host.rootView = Cards(pdf: pdf, turn: turn)
            RunLoop.main.run(until: Date().addingTimeInterval(1))
            return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }.pngData()
        }

        let before = picture(turn: 1)
        XCTAssertEqual(picture(turn: 2), before, "Nothing changed")
        pdf.lastOpenedPage = 7
        let read = picture(turn: 3)
        XCTAssertNotEqual(read, before, "The page is missing")
        pdf.isFavorite = true
        XCTAssertNotEqual(picture(turn: 4), read, "The heart is missing")
    }

    private struct Cards: View {
        let pdf: PDFModelData
        let turn: Int
        var body: some View {
            LibraryGridCell(item: LibraryItem(pdf: pdf, isSelecting: false, isSelected: false, isBackedUp: false)).frame(width: 200)
        }
    }

    // MARK: - Sorting

    func test_sortOrders() throws {
        try seed([("Beta", 20), ("alpha 10", nil), ("Alpha 2", 5)])

        XCTAssertEqual(visibleTitles, ["Alpha 2", "Beta", "alpha 10"])
        library.sortOrder = .title
        XCTAssertEqual(visibleTitles, ["Alpha 2", "alpha 10", "Beta"])
        library.sortOrder = .dateAdded
        XCTAssertEqual(visibleTitles, ["Alpha 2", "alpha 10", "Beta"])
    }

    func test_dateAdded_followsTheOrderDocumentsWereSavedIn() throws {
        let titles = (1 ... 30).map { "Document \($0)" }
        for title in titles { try seed([(title, nil)]) }
        library.sortOrder = .dateAdded
        XCTAssertEqual(visibleTitles, titles.reversed())
    }

    func test_sortOrder_isRememberedForTheNextLaunch() {
        library.sortOrder = .title
        XCTAssertEqual(PDFListViewModel(repository: repository).sortOrder, .title)
    }

    func test_recent_onlyShowsOpenedDocuments_newestFirst() throws {
        try seed([("A", 20), ("B", nil), ("C", 5)])
        library.sortOrder = .title
        controller.show(.recent)
        XCTAssertEqual(visibleTitles, ["C", "A"])
        XCTAssertEqual(library.recentlyOpened.map(\.displayTitle), ["C", "A"])
    }

    // MARK: - Folders

    func test_droppingOneOfSeveralSelectedCovers_movesThemAll() throws {
        try seed([("A", nil), ("B", nil), ("C", nil)])
        library.createFolder(title: "Folder")
        waitUntil { self.library.folders.count == 1 }

        library.enterMultiSelectMode(with: "A")
        library.toggleSelection(for: "B")
        controller.moveDropped("A", to: library.folders[0])

        waitUntil { self.library.folders.first?.pdfIds.count == 2 }
        XCTAssertEqual(Set(library.folders[0].pdfIds), ["A", "B"])
        XCTAssertFalse(library.isMultiSelectMode)
    }

    func test_droppingAnUnselectedCover_movesOnlyThatOne() throws {
        try seed([("A", nil), ("B", nil)])
        library.createFolder(title: "Folder")
        waitUntil { self.library.folders.count == 1 }

        controller.moveDropped("B", to: library.folders[0])
        waitUntil { self.library.folders.first?.pdfIds == ["B"] }
    }

    func test_newFolderFromMove_takesTheDocumentsWithIt() throws {
        try seed([("A", nil), ("B", nil), ("C", nil)])
        controller.pdfsToMove = library.allPdfModels.filter { $0.key != "C" }
        controller.startNewFolder(for: controller.pdfsToMove)
        XCTAssertTrue(controller.pdfsToMove.isEmpty, "The sheet closes before the name is asked")

        controller.folderName = "Work"
        controller.saveFolderName()
        waitUntil { self.library.folders.first.map { Set($0.pdfIds) } == ["A", "B"] }

        // The next folder starts empty again.
        controller.folderName = "Home"
        controller.saveFolderName()
        waitUntil { self.library.folders.count == 2 }
        XCTAssertEqual(library.folders.map(\.title), ["Work", "Home"])
        XCTAssertEqual(library.folders[1].pdfIds, [])
    }

    func test_newFolder_takesDocumentsOutOfTheirOldFolder() throws {
        try seed([("A", nil), ("B", nil)])
        library.createFolder(title: "Old", containing: library.allPdfModels)
        waitUntil { self.library.folders.first?.pdfIds.count == 2 }

        library.createFolder(title: "New", containing: library.allPdfModels.filter { $0.key == "A" })
        waitUntil { self.library.folders.map(\.pdfIds) == [["B"], ["A"]] }
    }

    func test_openingAndClosingAFolder() throws {
        try seed([("A", nil), ("B", nil)])
        library.createFolder(title: "Folder", containing: library.allPdfModels.filter { $0.key == "A" })
        waitUntil { self.library.folders.count == 1 }

        library.searchText = "B"
        controller.openFolder(library.folders[0])
        XCTAssertEqual(visibleTitles, ["A"], "An old search does not hide what is in the folder")
        XCTAssertEqual(library.documents(in: library.folders[0]).map(\.key), ["A"])

        library.searchText = "zzz"
        controller.closeFolder()
        XCTAssertEqual(library.currentSelection, .all)
        XCTAssertEqual(visibleTitles.count, 2)
    }

    func test_blankFolderName_isIgnored_andRenameKeepsDocuments() throws {
        try seed([("A", nil)])
        controller.folderName = "   "
        controller.saveFolderName()
        XCTAssertTrue(library.folders.isEmpty)

        controller.folderName = " Work "
        controller.saveFolderName()
        waitUntil { self.library.folders.first?.title == "Work" }
        controller.moveDropped("A", to: library.folders[0])
        waitUntil { self.library.folders.first?.pdfIds == ["A"] }

        controller.startRenaming(library.folders[0])
        XCTAssertEqual(controller.folderName, "Work")
        controller.folderName = "Home"
        controller.saveFolderName()
        waitUntil { self.library.folders.first?.title == "Home" }
        XCTAssertEqual(library.folders.map(\.pdfIds), [["A"]])
    }

    // MARK: - Opening

    func test_missingFile_asksInsteadOfOpening_andCanBeLocated() throws {
        try seed([("A", 5)])
        try FileManager.default.removeItem(at: directory.appendingPathComponent("A.pdf"))
        let pdf = try XCTUnwrap(library.allPdfModels.first)

        controller.open(pdf)
        XCTAssertNil(controller.openDocument)
        XCTAssertEqual(controller.missingPDF, pdf)

        let moved = try makePDF("Moved")
        controller.locateMissingFile()
        controller.finishLocating([BookmarkDataClass(data: try moved.bookmarkData(), key: "other")])
        waitUntil { self.library.allPdfModels.first?.title == "Moved" }

        let located = try XCTUnwrap(library.allPdfModels.first)
        XCTAssertEqual(located.key, "A")
        XCTAssertNotNil(located.lastOpenTime)
        controller.open(located)
        XCTAssertEqual(controller.openDocument, located)
    }

    // MARK: - Free limit

    func test_free_importsOnlyTheFirstFive_thenExplains() throws {
        try importAndFinish(files(1 ... 8))
        XCTAssertEqual(Set(library.allPdfModels.map(\.key)), Set((1 ... 5).map { "New \($0)" }))
        XCTAssertFalse(controller.plan.isShowingPremiumAlert, "Not while the import sheet is up")

        controller.importSheetClosed()
        XCTAssertTrue(controller.plan.isShowingPremiumAlert)
        XCTAssertEqual(controller.plan.premiumAlertMessage, AppStrings.Premium.pdfsLeftOutMessage(3))
    }

    func test_free_countsWhatIsAlreadyInTheLibrary_butNotDuplicates() throws {
        try seed([("A", nil), ("B", nil), ("C", nil)])
        let duplicate = BookmarkDataClass(data: try makePDF("A").bookmarkData(), key: "A")
        controller.importFiles([duplicate] + (try files(1 ... 3)))
        XCTAssertEqual(library.importViewModel?.importItems.map(\.bookmarkData.key), ["A", "New 1", "New 2"])
    }

    func test_free_exactlyFive_showsNoPremiumMessage() throws {
        controller.importFiles(try files(1 ... 5))
        XCTAssertEqual(library.importViewModel?.totalCount, 5)
        controller.importSheetClosed()
        XCTAssertFalse(controller.plan.isShowingPremiumAlert)
    }

    func test_free_fullLibrary_explainsWithoutImporting() throws {
        try seed(["A", "B", "C", "D", "E"].map { ($0, nil) })
        controller.startImport()
        XCTAssertFalse(controller.isPickingFiles)
        XCTAssertTrue(controller.plan.isShowingPremiumAlert)

        controller.plan.isShowingPremiumAlert = false
        controller.importFiles(try files(1 ... 1))
        XCTAssertNil(library.importViewModel)
        XCTAssertTrue(controller.plan.isShowingPremiumAlert)
    }

    func test_premium_importsEverything() throws {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05)) // the plan's first value has arrived
        controller.plan.isPremium = true
        controller.importFiles(try files(1 ... 8))
        XCTAssertEqual(library.importViewModel?.totalCount, 8)
        controller.importSheetClosed()
        XCTAssertFalse(controller.plan.isShowingPremiumAlert)
    }

    private func files(_ numbers: ClosedRange<Int>) throws -> [BookmarkDataClass] {
        try numbers.map { BookmarkDataClass(data: try makePDF("New \($0)").bookmarkData(), key: "New \($0)") }
    }

    private func importAndFinish(_ files: [BookmarkDataClass]) throws {
        controller.importFiles(files)
        let viewModel = try XCTUnwrap(library.importViewModel)
        viewModel.startImport()
        waitUntil { viewModel.isCompleted }
    }

    // MARK: - Dropped files

    func test_droppedCopy_isReusedForTheSameFile_andDeletedWithTheDocument() throws {
        let original = try makePDF("Dropped")
        let first = try XCTUnwrap(DroppedPDFs.copy(of: original, into: directory))
        let second = try XCTUnwrap(DroppedPDFs.copy(of: original, into: directory))
        XCTAssertEqual(first.key, second.key)

        let pdf = model(bookmark: first)
        XCTAssertTrue(pdf.fileExists)
        DroppedPDFs.removeCopy(of: pdf, in: directory)
        XCTAssertFalse(pdf.fileExists)
        XCTAssertTrue(FileManager.default.fileExists(atPath: original.path))
    }

    func test_filesOutsideTheAppsCopies_areNeverDeleted() throws {
        let original = try makePDF("Original")
        let pdf = model(bookmark: BookmarkDataClass(data: try original.bookmarkData(), key: "k"))
        DroppedPDFs.removeCopy(of: pdf, in: directory)
        XCTAssertTrue(pdf.fileExists)
    }

    // MARK: - Helpers

    private var visibleTitles: [String] { library.visiblePdfModels.map(\.displayTitle) }

    private func model(bookmark: BookmarkDataClass) -> PDFModelData {
        PDFModelData(key: bookmark.key, bookmarkData: bookmark.data, annotationdata: nil,
                     isFavorite: false, lastOpenedPage: 0, lastOpenTime: nil)
    }

    /// Titles with how many minutes ago they were opened. The title is also the key.
    private func seed(_ documents: [(String, Double?)]) throws {
        let models = try documents.map { title, minutes in
            PDFModelData(key: title, bookmarkData: try makePDF(title).bookmarkData(), annotationdata: nil,
                         isFavorite: false, lastOpenedPage: 0, lastOpenTime: minutes.map { Date(timeIntervalSinceNow: -$0 * 60) })
        }
        let done = expectation(description: "saved and loaded")
        let work = repository.insert(pdfDatas: models)
            .flatMap { [library] _ in library!.loadPDFs() }
            .sink(receiveCompletion: { _ in done.fulfill() }, receiveValue: { _ in })
        wait(for: [done], timeout: 5)
        work.cancel()
    }

    private func makePDF(_ title: String) throws -> URL {
        let url = directory.appendingPathComponent("\(title).pdf")
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: title]
        try UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 300), format: format)
            .writePDF(to: url) { $0.beginPage() }
        return url
    }

    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date().addingTimeInterval(5)
        while !condition(), Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertTrue(condition(), "Condition not met in time", file: file, line: line)
    }
}
