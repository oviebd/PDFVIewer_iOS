//
//  PDFModelData.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 4/5/25.
//

import Foundation
import PDFKit

class PDFModelData: Identifiable {
    let id: String = UUID().uuidString
    let key: String
    var urlPath: String?
    var title: String?
    var author: String?
    let bookmarkData: Data?
    var annotationdata : Data?
    var isFavorite: Bool
    var lastOpenedPage: Int
    var lastOpenTime: Date?

    var thumbImage: UIImage?
    var totalPageCount: Int = 0

    init(key: String,
         bookmarkData: Data?,
         annotationdata : Data?,
         isFavorite: Bool,
         lastOpenedPage: Int,
         lastOpenTime: Date?) {
        self.key = key

        self.bookmarkData = bookmarkData
        self.isFavorite = isFavorite
        self.lastOpenedPage = lastOpenedPage
        self.lastOpenTime = lastOpenTime
        self.annotationdata = annotationdata

        decomposeBookmarkData()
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
    
    func decomposeBookmarkData() {
        guard let url = resolveSecureURL() else {
            return
        }
        defer { url.stopAccessingSecurityScopedResource() }

        
        guard let document = PDFDocument(url: url) else {
            print("Failed to open PDFDocument.")
            return
        }
        urlPath = url.absoluteString
        
        let page = document.page(at: 0)
        thumbImage = page?.thumbnail(of: CGSize(width: 100, height: 140), for: .cropBox)
        totalPageCount = document.pageCount
        author = document.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? "Unknown"
        let metadataTitle = (document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        title = metadataTitle.isEmpty ? url.lastPathComponent : metadataTitle
    }
    
    func resolveSecureURL() -> URL? {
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
