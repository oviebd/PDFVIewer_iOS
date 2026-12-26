//
//  PDFModelData.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 4/5/25.
//

import Foundation

class PDFModelData: Identifiable {
    let id: String = UUID().uuidString
    let key: String
    /// Names this document's entry in `ThumbnailStore`.
    let cacheID: String
    /// False when the file could not be opened as a PDF.
    let isReadable: Bool
    var title: String?
    var author: String?
    let bookmarkData: Data?
    var annotationdata : Data?
    var isFavorite: Bool
    var lastOpenedPage: Int
    var lastOpenTime: Date?

    var totalPageCount: Int = 0

    /// Uses cached details when there are any. Pass `readsFile` to open the PDF regardless.
    init(key: String,
         bookmarkData: Data?,
         annotationdata : Data?,
         isFavorite: Bool,
         lastOpenedPage: Int,
         lastOpenTime: Date?,
         readsFile: Bool = false) {
        self.key = key

        self.bookmarkData = bookmarkData
        self.isFavorite = isFavorite
        self.lastOpenedPage = lastOpenedPage
        self.lastOpenTime = lastOpenTime
        self.annotationdata = annotationdata

        let store = ThumbnailStore.shared
        cacheID = ThumbnailStore.id(key: key, bookmarkData: bookmarkData)
        let source = ThumbnailStore.Source(id: cacheID, bookmarkData: bookmarkData)
        let info = (readsFile ? nil : store.info(for: cacheID)) ?? store.readInfo(for: source)
        isReadable = info != nil
        title = info?.title
        author = info?.author
        totalPageCount = info?.pageCount ?? 0
    }
}

extension PDFModelData: Equatable, Hashable {
    // MARK: - Equatable

    static func == (lhs: PDFModelData, rhs: PDFModelData) -> Bool {
        return lhs.key == rhs.key
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) {
        hasher.combine(key)
    }
}

extension PDFModelData {
    
    /// The title without the ".pdf" of documents that are named after their file.
    var displayTitle: String {
        let title = title ?? AppStrings.PDFInfo.untitledDocument
        return title.lowercased().hasSuffix(".pdf") && title.count > 4 ? String(title.dropLast(4)) : title
    }

    /// False when the file was moved, deleted or not downloaded.
    var fileExists: Bool {
        guard let url = resolveSecureURL() else { return false }
        defer { url.stopAccessingSecurityScopedResource() }
        return FileManager.default.fileExists(atPath: url.path)
    }

    /// What changes about a document while the library is showing it. A view that only holds the
    /// document looks the same to SwiftUI after a change, so it wouldn't be drawn again.
    struct Status: Equatable {
        let lastOpenedPage: Int
        let lastOpenTime: Date?
        let isFavorite: Bool
    }

    var status: Status { Status(lastOpenedPage: lastOpenedPage, lastOpenTime: lastOpenTime, isFavorite: isFavorite) }

    /// How far the reader got, 0...1. Nil for a document that was never opened.
    var readingProgress: Double? {
        guard lastOpenTime != nil, totalPageCount > 0 else { return nil }
        return min(1, Double(max(1, lastOpenedPage)) / Double(totalPageCount))
    }

    var coverSource: ThumbnailStore.Source {
        ThumbnailStore.Source(id: cacheID, bookmarkData: bookmarkData)
    }

    func resolveSecureURL() -> URL? {
        Self.secureURL(from: bookmarkData)
    }

    static func secureURL(from bookmarkData: Data?) -> URL? {
        guard let bookmarkData = bookmarkData else { return nil }
        var isStale = false
        do {
            let url = try URL(resolvingBookmarkData: bookmarkData, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
            // External (security-scoped) bookmarks return `true` and require the
            // access to be balanced with `stopAccessingSecurityScopedResource()`.
            // Sandbox bookmarks (e.g. cloud-imported copies living in our own
            // Documents dir) return `false` but are still fully accessible, so
            // we return the URL regardless. Truly broken bookmarks throw above.
            _ = url.startAccessingSecurityScopedResource()
            return url
        } catch {
            print("Error resolving bookmark: \(error)")
            return nil
        }
    }

}

extension PDFModelData {
    func toCoereDataModel() -> PDFCoreDataModel {
        return PDFCoreDataModel(key: key,
                                bookmarkData: bookmarkData,
                                annotationdata: annotationdata,
                                isFavourite: isFavorite,
                                lastOpenPage: lastOpenedPage,
                                lastOpenTime: lastOpenTime)
    }
}

let sampleUrl: URL = Bundle.main.url(forResource: "sample1", withExtension: "pdf")!

let samplePDFModelData = PDFModelData(key: "sample_pdf_001", bookmarkData: sampleUrl.toBookmarData(), annotationdata: nil, isFavorite: false, lastOpenedPage: 0, lastOpenTime: nil)

// let samplePDFFile = PDFModelData(
//    name: "Sample Document",
//    url: URL(fileURLWithPath: "/path/to/sample.pdf"), data: nil,
//    metadata: PDFMetadata(
//        image: nil, author: "Sample author", title: "Sample title"
//    ),
//    pdfKey: "sample_pdf_001", isFavorite: false
// )

// static func maptoPDFFile(url: URL, coreDataModel : PDFCoreDataModel) -> PDFFile {
//    guard let document = PDFDocument(url: url) else {
//        return PDFFile(name: url.lastPathComponent, url: url, data: coreDataModel.data, metadata: PDFMetadata(image: nil, author: "Unknown", title: url.lastPathComponent), pdfKey: coreDataModel.key, isFavorite: false)
//    }
//
//    let page = document.page(at: 0)
//    let image = page?.thumbnail(of: CGSize(width: 100, height: 140), for: .cropBox)
//    let author = document.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? "Unknown"
//    let title = document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String ?? url.lastPathComponent
//
//    return PDFFile(name: url.lastPathComponent, url: url, data: coreDataModel.data, metadata: PDFMetadata(image: image, author: author, title: title), pdfKey: coreDataModel.key, isFavorite: coreDataModel.isFavourite)
// }

//
// let samplePDFFile = PDFFile(
//    name: "Sample Document",
//    url: URL(fileURLWithPath: "/path/to/sample.pdf"), data: nil,
//    metadata: PDFMetadata(
//        image: nil, author: "Sample author", title: "Sample title"
//    ),
//    pdfKey: "sample_pdf_001", isFavorite: false
// )
