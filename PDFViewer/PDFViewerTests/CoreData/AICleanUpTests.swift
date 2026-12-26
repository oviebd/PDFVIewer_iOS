//
//  AICleanUpTests.swift
//  PDFViewerTests
//

import Combine
import CoreData
@testable import PDFViewer
import XCTest

final class AICleanUpTests: XCTestCase {
    private var cancellables = Set<AnyCancellable>()
    private let files = DocumentFiles.temporary()
    private let suite = "AICleanUpTests"

    override func tearDown() {
        try? FileManager.default.removeItem(at: files.directory)
        UserDefaults.standard.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    func test_deletingADocument_deletesOnlyItsSavedText() throws {
        let sut = try makeSUT()
        for key in ["first", "second"] {
            files.save(SavedText(fingerprint: "1", pageCount: 1, pages: [PageText(page: 1, text: key)], waiting: []), for: key)
            files.save(SavedSummaries(fingerprint: "1"), for: key)
        }

        wait(for: sut.delete(pdfKey: "first"))

        XCTAssertNil(files.text(for: "first"))
        XCTAssertNil(files.summaries(for: "first"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: files.folder(for: "first").path))
        XCTAssertEqual(files.text(for: "second")?.pages.first?.text, "second")
    }

    func test_oldIndex_isClearedOnce_andTheLibraryStays() throws {
        let sut = try makeSUT()
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addOldIndex(to: sut)
        XCTAssertEqual(counts(in: sut), [2, 1, 1])

        sut.clearOldAIIndex(defaults: defaults)
        XCTAssertEqual(counts(in: sut), [2, 0, 0])

        addOldIndex(to: sut)
        sut.clearOldAIIndex(defaults: defaults)
        XCTAssertEqual(counts(in: sut), [2, 1, 1], "Only once")
    }

    // MARK: - Helpers

    private func makeSUT() throws -> PDFLocalDataStore {
        let folder = files.directory.appending(path: "store")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sut = try PDFLocalDataStore(storeURL: folder.appending(path: "db.sqlite"), documentFiles: files)
        wait(for: sut.insert(pdfDatas: ["first", "second"].map { createDummyPDFCoreDataModel(key: $0) }))
        return sut
    }

    private func wait(for publisher: AnyPublisher<Bool, Error>) {
        let done = expectation(description: "done")
        publisher.sink { if case let .failure(error) = $0 { XCTFail("\(error)") }; done.fulfill() } receiveValue: { XCTAssertTrue($0) }
            .store(in: &cancellables)
        wait(for: [done], timeout: 5)
    }

    private func addOldIndex(to sut: PDFLocalDataStore) {
        sut.context.performAndWait {
            let chunk = DocumentChunkEntity(context: sut.context)
            (chunk.chunkID, chunk.documentKey, chunk.text) = ("1", "first", "Old text")
            let index = DocumentAIIndexEntity(context: sut.context)
            (index.documentKey, index.fingerprint, index.updatedAt) = ("first", "1", Date())
            do { try sut.context.save() } catch { XCTFail("\(error)") }
        }
    }

    private func counts(in sut: PDFLocalDataStore) -> [Int] {
        sut.context.performAndWait {
            ["PDFEntity", "DocumentChunkEntity", "DocumentAIIndexEntity"].map {
                (try? sut.context.count(for: NSFetchRequest<NSManagedObject>(entityName: $0))) ?? -1
            }
        }
    }
}
