//
//  DocumentTextTests.swift
//  PDFViewerTests
//

import PDFKit
@testable import PDFViewer
import XCTest

final class DocumentTextTests: XCTestCase {
    private let files = DocumentFiles.temporary()
    private let recognizer = FakeRecognizer()
    private var urls: [URL] = []

    override func tearDown() {
        for url in urls + [files.directory] { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: - Reading

    func test_readsText_withoutTheHeader() async throws {
        let sut = try makeSUT(TestPDF.text(paragraphs(12), header: "The Handbook, page"))
        let read = try await sut.text(near: 1)
        XCTAssertEqual(read.pages.count, 12)
        XCTAssertEqual(read.waiting, 0)
        XCTAssertFalse(read.pages.contains { $0.text.contains("Handbook") })
        XCTAssertTrue(read.pages[4].text.contains("Paragraph 5"))
        XCTAssertTrue(recognizer.pagesRead.isEmpty, "Nothing to recognize")
    }

    func test_formsWithTheSameTextOnEveryPage_keepIt() async throws {
        let form = "Application for a berth\nName\nAddress\nLength of the boat in metres\nSignature of the harbour master"
        let sut = try makeSUT(TestPDF.text(Array(repeating: form, count: 12)))
        let read = try await sut.text(near: 1)
        XCTAssertEqual(read.pages.count, 12)
        XCTAssertTrue(read.pages[0].text.contains("berth"))
        XCTAssertTrue(recognizer.pagesRead.isEmpty)
    }

    func test_scan_isRecognized_startingAtTheOpenPage() async throws {
        let sut = try makeSUT(TestPDF.scan(pages: 10))
        try await finish(sut, from: 6)
        XCTAssertEqual(recognizer.pagesRead, [6, 7, 8, 9, 10, 5, 4, 3, 2, 1])
        let recognized = await sut.recognizedPages()
        XCTAssertEqual(recognized.count, 10)
        XCTAssertTrue(recognized[3]?.contains("page 3") == true)
    }

    func test_watermark_isNotTheTextOfAScan() async throws {
        let sut = try makeSUT(TestPDF.scan(pages: 8, watermark: "Downloaded from www.example-books.com, the home of free books for everyone"))
        try await finish(sut)
        let read = try await sut.text(near: 1)
        XCTAssertEqual(recognizer.pagesRead.count, 8)
        XCTAssertFalse(read.pages.contains { $0.text.contains("example-books") })
    }

    func test_watermarkOnSomePages_isNotTextEither() async throws {
        recognizer.text = { _ in "" }
        let sut = try makeSUT(TestPDF.scan(pages: 12, watermark: "www.books.example", every: 4))
        try await finish(sut)
        await assertThrows(.unreadableScan) { try await sut.text(near: 1) }
    }

    func test_readableCover_onAnUnreadableScan_isNotTheBook() async throws {
        recognizer.text = { $0 == 1 ? "Read this and many other books online at www.books.example, or write to us" : "" }
        let sut = try makeSUT(TestPDF.scan(pages: 30))
        await assertThrows(.unreadableScan) { try await sut.text(near: 1) }
        try await finish(sut)
        await assertThrows(.unreadableScan) { try await sut.text(near: 1) }
    }

    func test_oneScannedPage_withAWatermark_isRecognizedToo() async throws {
        let sut = try makeSUT(TestPDF.scan(pages: 1, watermark: "Scanned with ScanApp"))
        let read = try await sut.text(near: 1)
        XCTAssertTrue(read.pages.first?.text.contains("Recognized") == true)
    }

    func test_questionAboutAScan_waitsOnlyForThePagesAround() async throws {
        recognizer.delay = .milliseconds(20)
        let sut = try makeSUT(TestPDF.scan(pages: 40))
        let read = try await sut.text(near: 20)
        XCTAssertLessThan(read.pages.count, 15)
        XCTAssertTrue(read.pages.contains { $0.page == 20 })
        XCTAssertGreaterThan(read.waiting, 20)
        await sut.stop()
    }

    func test_wantedPage_comesFirst_evenWhileResting() async throws {
        let sut = try makeSUT(TestPDF.scan(pages: 12), shouldRest: { true })
        await sut.start(at: 1)
        let pages = try await sut.text(ofPages: 9 ... 9)
        XCTAssertEqual(pages.map(\.page), [9])
        XCTAssertEqual(recognizer.pagesRead, [9], "Low Power Mode holds back everything nobody asked for")
        let progress = await sut.progress()
        XCTAssertEqual(progress.total, 12)
        await sut.stop()
    }

    // MARK: - Stopping and going on

    func test_closing_stops_andReopeningGoesOn() async throws {
        recognizer.delay = .milliseconds(20)
        let url = try TestPDF.scan(pages: 20)
        let first = try makeSUT(url)
        await first.start(at: 1)
        while recognizer.pagesRead.count < 5 { try await Task.sleep(for: .milliseconds(10)) }
        await first.stop()
        let read = recognizer.pagesRead.count
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertLessThanOrEqual(recognizer.pagesRead.count, read + 1, "Goes on after closing")

        let second = try makeSUT(url)
        try await finish(second)
        XCTAssertEqual(Set(recognizer.pagesRead).count, 20)
        XCTAssertLessThanOrEqual(recognizer.pagesRead.count, 21, "Starts over instead of going on")
    }

    func test_secondOpening_needsNoRecognition() async throws {
        let url = try TestPDF.scan(pages: 5)
        try await finish(makeSUT(url))
        try await finish(makeSUT(url))
        XCTAssertEqual(recognizer.pagesRead.count, 5)
    }

    func test_replacedFile_isReadAgain() async throws {
        let url = try TestPDF.text(paragraphs(2))
        _ = try await makeSUT(url).text(near: 1)
        try FileManager.default.removeItem(at: url)
        try FileManager.default.moveItem(at: TestPDF.text(["Something completely different is on this page."]), to: url)
        let read = try await makeSUT(url).text(near: 1)
        XCTAssertEqual(read.pages.count, 1)
        XCTAssertTrue(read.pages[0].text.contains("different"))
    }

    func test_brokenRecognition_givesUp_andTriesNextTime() async throws {
        let url = try TestPDF.scan(pages: 9)
        recognizer.fails = true
        await assertThrows(.unreadableScan) { try await self.makeSUT(url).text(near: 1) }
        recognizer.fails = false
        let read = try await makeSUT(url).text(near: 1)
        XCTAssertFalse(read.pages.isEmpty)
    }

    // MARK: - Nothing to read

    func test_nothingToRead_saysWhy() async throws {
        recognizer.text = { _ in "" }
        await assertThrows(.noText) { try await self.makeSUT(TestPDF.text(["", ""])).text(near: 1) }
        await assertThrows(.unreadableScan) { try await self.makeSUT(TestPDF.scan(pages: 3)).text(near: 1) }
        await assertThrows(.cannotOpen) { try await self.makeSUT(URL.temporaryDirectory.appending(path: "missing.pdf")).text(near: 1) }
        await assertThrows(.cannotOpen) { try await DocumentText(documentID: "x", url: nil, files: self.files).text(near: 1) }
    }

    // MARK: - Files

    func test_files_areLeftOutOfBackups_andDeleted() async throws {
        let sut = try makeSUT(TestPDF.text(paragraphs(1)))
        _ = try await sut.text(near: 1)
        XCTAssertNotNil(files.text(for: "doc"))
        XCTAssertEqual(try files.directory.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
        files.delete("doc")
        XCTAssertNil(files.text(for: "doc"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: files.folder(for: "doc").path))
    }

    func test_documentKeys_areSafeFileNames() {
        let folder = files.folder(for: "/private/var/../Some Book.pdf")
        XCTAssertEqual(folder.deletingLastPathComponent().lastPathComponent, files.directory.lastPathComponent)
    }

    // MARK: - Size

    func test_longDocument_isReadQuickly() async throws {
        let sut = try makeSUT(TestPDF.text(paragraphs(300)))
        let start = Date()
        let read = try await sut.text(near: 150)
        let passages = await sut.passages(for: "What is in paragraph 217?", after: nil, limit: 3)
        XCTAssertEqual(read.pages.count, 300)
        XCTAssertEqual(passages.first?.page, 217)
        XCTAssertLessThan(Date().timeIntervalSince(start), 20)
    }

    // MARK: - Helpers

    private func paragraphs(_ count: Int) -> [String] {
        (1 ... count).map { number in
            // Letters instead of digits, because digits don't tell pages apart.
            let name = String(number).map { "abcdefghij"[String.Index(utf16Offset: $0.wholeNumberValue!, in: "abcdefghij")] }
            return (1 ... 5).map { "Paragraph \(number), line \($0) for \(String(name)): boats, oars and the weather on the lake" }.joined(separator: "\n")
        }
    }

    private func makeSUT(_ url: URL, shouldRest: @escaping @Sendable () -> Bool = { false }) throws -> DocumentText {
        urls.append(url)
        return DocumentText(documentID: "doc", url: url, files: files, recognizer: recognizer, shouldRest: shouldRest)
    }

    private func finish(_ sut: DocumentText, from page: Int = 1, file: StaticString = #filePath, line: UInt = #line) async throws {
        await sut.start(at: page)
        for _ in 0 ..< 1500 {
            if await sut.progress().stage == .finished { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Never finished", file: file, line: line)
    }
}

final class PassageIndexTests: XCTestCase {
    func test_rareWords_countMoreThanCommonOnes() {
        var index = PassageIndex()
        for page in 1 ... 20 { index.add(page: page, text: "The club and its boats. The boats of the club are on the lake.") }
        index.add(page: 21, text: "Varnish the hull of a boat every two years.")
        XCTAssertEqual(index.best(for: "When does the club varnish its boats?", limit: 1).first?.page, 21)
    }

    func test_wordEndingsAndAccents_dontMatter() {
        var index = PassageIndex()
        index.add(page: 1, text: "Reservations are made in the café.")
        index.add(page: 2, text: "Nothing to see here at all.")
        XCTAssertEqual(index.best(for: "reservation", limit: 5).map(\.page), [1])
        XCTAssertEqual(index.best(for: "CAFE", limit: 5).map(\.page), [1])
    }

    func test_languagesWithoutSpaces_areFound() {
        var index = PassageIndex()
        index.add(page: 1, text: "会員は船を予約できます。")
        index.add(page: 2, text: "冬は土曜日だけ開いています。")
        XCTAssertEqual(index.best(for: "土曜日は開いていますか", limit: 1).first?.page, 2)
    }

    func test_followUp_usesTheQuestionBefore_butLess() {
        var index = PassageIndex()
        index.add(page: 1, text: "The Kingfisher is the largest boat. It weighs 90 kilos.")
        index.add(page: 2, text: "The Heron is small and steady.")
        XCTAssertEqual(index.best(for: "And how heavy is it?", after: "Tell me about the Kingfisher", limit: 1).first?.page, 1)
        XCTAssertEqual(index.best(for: "Is the Heron steady?", after: "Tell me about the Kingfisher", limit: 1).first?.page, 2)
    }

    func test_onlyCommonWords_findNothing() {
        var index = PassageIndex()
        index.add(page: 1, text: "What is this about?")
        XCTAssertTrue(index.best(for: "What is this about?", limit: 5).isEmpty)
    }

    func test_pieces_coverTheWholeText() {
        let words = (1 ... 900).map { "word\($0)" }
        let pieces = PassageIndex.pieces(of: words.joined(separator: " "))
        XCTAssertGreaterThan(pieces.count, 4)
        XCTAssertTrue(pieces.allSatisfy { $0.count <= PassageIndex.passageLength * 5 / 4 })
        XCTAssertEqual(Set(pieces.flatMap { $0.split(separator: " ").map(String.init) }), Set(words))
        XCTAssertEqual(PassageIndex.pieces(of: String(repeating: "x", count: 5000)).joined().count, 5000, "No spaces at all")
    }

    func test_handbook_rightPageIsAmongTheFirst() {
        var index = PassageIndex()
        for (number, page) in QuestionSet.pages.enumerated() { index.add(page: number + 1, text: page) }
        for question in QuestionSet.questions where !question.pages.isEmpty {
            let pages = index.best(for: question.text, limit: 6).map(\.page)
            XCTAssertFalse(question.pages.isDisjoint(with: pages), question.text)
        }
    }
}

final class TextRecognizerTests: XCTestCase {
    /// What Vision makes of a Bangla page, with full confidence.
    func test_misreadBangla_isNotText() {
        XCTAssertTrue(VisionTextRecognizer.isMisread("जनूवामटकड़ लूयिका यूऊतमण पथटक वकागिक जागात नाउयात जव रेत्यात मवकनमाम यरेठ अतः गरेट विछाव जाबाजीज माकना नम कटर तयाथकति"))
        XCTAssertTrue(VisionTextRecognizer.isMisread("www.BDeBooks.com जिकिटेत जोका व्यागाटज़न डाना ससनान जकन्निन जटनत धकणे जनिका कटतटर् धकलनिन"))
    }

    func test_realText_isKept() {
        for text in ["नाव को किनारे पर बाँधकर रखना चाहिए। क्लब के सभी सदस्य सुबह सात बजे से शाम नौ बजे तक नाव ले सकते हैं।",
                     "नाव किनाऱ्याला बांधून ठेवावी. हवामान खराब असेल तर कोणीही तलावात जात नाही. जॅकेट घालणे आवश्यक आहे. हा नियम वर्षभर लागू असतो आणि तो मोडणाऱ्याला दंड भरावा लागतो.",
                     "The boats are kept in the shed.", "क्लब", "", "القوارب محفوظة في السقيفة"] {
            XCTAssertFalse(VisionTextRecognizer.isMisread(text), text)
        }
    }
}

final class PageCleanerTests: XCTestCase {
    func test_invisibleCharacters_areRemoved() {
        XCTAssertEqual("Cover\0\0\0".withoutControlCharacters, "Cover")
        XCTAssertEqual("One\u{1}\ttwo\nthree\u{7F}, é 漢字 👩‍🚀".withoutControlCharacters, "One\ttwo\nthree, é 漢字 👩‍🚀")
    }

    func test_contentsPages_areRecognized() {
        XCTAssertTrue(PageCleaner.isList("Contents\n1 Boats 12\n2 Oars 18\n3 Weather 25"))
        XCTAssertFalse(PageCleaner.isList("The club was founded in 1921\nby six friends who\nshared one boat."))
    }

    func test_headersAndPageNumbers_areRemoved_butRepeatedLinesInTheTextStay() {
        let pages = (1 ... 10).map { "The Lake Book\nPage \($0) starts here with its own words\nTotal\nand ends with other words \($0 * 7)x\n\($0)" }
        let cleaner = PageCleaner(pages: pages)
        let clean = cleaner.clean("The Lake Book\nIts very own line\nTotal\nAnother line\n12")
        XCTAssertEqual(clean, "Its very own line\nTotal\nAnother line")
    }

    func test_shortDocuments_loseNothing() {
        let cleaner = PageCleaner(pages: ["Invoice\n1", "Invoice\n2"])
        XCTAssertEqual(cleaner.clean("Invoice\n1"), "Invoice\n1")
    }

    func test_watermarkOnly_hasNoLettersOfItsOwn() {
        let cleaner = PageCleaner(pages: Array(repeating: "www.example.com", count: 6))
        XCTAssertEqual(cleaner.ownLetters(in: "www.example.com"), 0)
        XCTAssertGreaterThan(cleaner.ownLetters(in: "www.example.com\nReal text"), 0)
    }
}
