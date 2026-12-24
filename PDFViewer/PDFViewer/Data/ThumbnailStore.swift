//
//  ThumbnailStore.swift
//  PDFViewer
//
//  Disk cache for what the library shows about each document, so listing the
//  library does not open every PDF. Everything here can be rebuilt from the files.
//

import CryptoKit
import os
import PDFKit
import UIKit

/// What the library shows about a document, plus enough to notice that the file changed.
struct DocumentInfo: Codable, Equatable {
    var title: String
    var author: String
    var pageCount: Int
    var fileSize: Int?
    var modifiedAt: Date?
}

final class ThumbnailStore {
    struct Cover {
        let image: UIImage?
        let isMissing: Bool
    }

    /// The parts of a document needed to draw its cover away from the main thread.
    struct Source {
        let id: String
        let bookmarkData: Data?
    }

    static let shared = ThumbnailStore(
        directory: URL.cachesDirectory.appending(path: "DocumentCovers", directoryHint: .isDirectory)
    )

    private static let bucketWidths = [180, 360, 540, 720, 1080]
    private static let cloudWidth: CGFloat = 360

    private let directory: URL
    private let images = NSCache<NSString, UIImage>()
    private let state = OSAllocatedUnfairLock(initialState: State())
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        return queue
    }()

    private struct State {
        var infos: [String: DocumentInfo] = [:]
        /// Documents whose file was compared with the cache since launch.
        var checked: Set<String> = []
    }

    init(directory: URL) {
        self.directory = directory
        images.totalCostLimit = 64 * 1024 * 1024
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// The bookmark is part of the identity, so a different file never picks up another one's cover.
    static func id(key: String, bookmarkData: Data?) -> String {
        var hash = SHA256()
        hash.update(data: Data(key.utf8))
        hash.update(data: bookmarkData ?? Data())
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Covers are kept in a few widths, so resizing a grid does not redraw them all.
    static func bucket(for pixelWidth: CGFloat) -> Int {
        bucketWidths.first { CGFloat($0) >= pixelWidth } ?? bucketWidths[bucketWidths.count - 1]
    }

    // MARK: - Title, author and page count

    func info(for id: String) -> DocumentInfo? {
        if let info = state.withLock({ $0.infos[id] }) { return info }
        guard let data = try? Data(contentsOf: infoURL(id)),
              let info = try? JSONDecoder().decode(DocumentInfo.self, from: data) else { return nil }
        state.withLock { $0.infos[id] = info }
        return info
    }

    /// Opens the PDF and caches what it finds. Nil when the file is missing or is not a PDF.
    @discardableResult
    func readInfo(for source: Source) -> DocumentInfo? {
        withFile(source) { url in
            guard let document = PDFDocument(url: url) else { return nil }
            return save(Self.info(from: document, at: url), for: source.id)
        }
    }

    private func save(_ info: DocumentInfo, for id: String) -> DocumentInfo {
        state.withLock { state in
            state.infos[id] = info
            state.checked.insert(id)
        }
        try? JSONEncoder().encode(info).write(to: infoURL(id), options: .atomic)
        return info
    }

    func remove(_ id: String) {
        state.withLock { state in
            state.infos[id] = nil
            state.checked.remove(id)
        }
        try? FileManager.default.removeItem(at: infoURL(id))
        removeCovers(id)
    }

    // MARK: - Covers

    /// The sharpest cover already in memory. Never touches the disk, so it is safe while scrolling.
    func coverInMemory(for id: String) -> UIImage? {
        Self.bucketWidths.reversed().lazy.compactMap { self.images.object(forKey: self.imageKey(id, $0)) }.first
    }

    /// Loads or draws the cover in the background. Nil when the caller was cancelled first.
    func cover(for source: Source, pixelWidth: CGFloat) async -> Cover? {
        let bucket = Self.bucket(for: pixelWidth)
        let operation = CoverOperation { self.loadCover(for: source, bucket: bucket) }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                // Also runs for an operation cancelled before it started.
                operation.completionBlock = { continuation.resume(returning: operation.cover) }
                queue.addOperation(operation)
            }
        } onCancel: {
            operation.cancel()
        }
    }

    /// A cover to store next to an iCloud backup. Blocks, so call it from a background queue.
    func coverData(for source: Source) -> Data? {
        loadCover(for: source, bucket: Self.bucket(for: Self.cloudWidth)).image?.jpegData(compressionQuality: 0.7)
    }

    private func loadCover(for source: Source, bucket: Int) -> Cover {
        let isMissing = !refreshIfChanged(source)
        let key = imageKey(source.id, bucket)
        if let image = images.object(forKey: key) { return Cover(image: image, isMissing: isMissing) }

        let url = coverURL(source.id, bucket)
        if let image = UIImage(contentsOfFile: url.path)?.preparingForDisplay() {
            remember(image, for: key)
            return Cover(image: image, isMissing: isMissing)
        }

        let drawn = withFile(source) { fileURL in
            PDFDocument(url: fileURL)?.page(at: 0).flatMap { Self.draw($0, pixelWidth: CGFloat(bucket)) }
        }
        if let drawn {
            remember(drawn, for: key)
            try? drawn.jpegData(compressionQuality: 0.85)?.write(to: url, options: .atomic)
        }
        // A missing file keeps the last cover we have, at whatever size.
        return Cover(image: drawn ?? anyCoverOnDisk(source.id), isMissing: isMissing)
    }

    /// Compares the file with the cache once per launch. False when the file cannot be found.
    private func refreshIfChanged(_ source: Source) -> Bool {
        if state.withLock({ $0.checked.contains(source.id) }) { return true }
        let isFound: Bool? = withFile(source) { url in
            guard let attributes = Self.attributes(of: url) else { return nil }
            if let info = info(for: source.id),
               info.fileSize != attributes.size || info.modifiedAt != attributes.modifiedAt {
                removeCovers(source.id)
                if let document = PDFDocument(url: url) {
                    _ = save(Self.info(from: document, at: url), for: source.id)
                }
            }
            return true
        }
        guard isFound == true else { return false }
        state.withLock { _ = $0.checked.insert(source.id) }
        return true
    }

    // MARK: - Drawing

    /// Fills a 4:5 cover with the top of the page. The page is opaque white, as on paper.
    static func draw(_ page: PDFPage, pixelWidth: CGFloat) -> UIImage? {
        var size = page.bounds(for: .cropBox).size
        if page.rotation % 180 != 0 { size = CGSize(width: size.height, height: size.width) }
        guard size.width > 0, size.height > 0 else { return nil }

        let cover = CGSize(width: pixelWidth, height: pixelWidth / AppSpacing.coverAspectRatio)
        let scale = max(cover.width / size.width, cover.height / size.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: cover, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: cover))
            let context = renderer.cgContext
            context.translateBy(x: (cover.width - size.width * scale) / 2, y: size.height * scale)
            context.scaleBy(x: scale, y: -scale)
            page.draw(with: .cropBox, to: context)
        }
    }

    // MARK: - Files

    private static func info(from document: PDFDocument, at url: URL) -> DocumentInfo {
        func text(_ attribute: PDFDocumentAttribute) -> String {
            (document.documentAttributes?[attribute] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        let title = text(.titleAttribute), author = text(.authorAttribute)
        let attributes = attributes(of: url)
        return DocumentInfo(
            title: title.isEmpty ? url.lastPathComponent : title,
            author: author.isEmpty ? AppStrings.PDFInfo.unknownAuthor : author,
            pageCount: document.pageCount,
            fileSize: attributes?.size,
            modifiedAt: attributes?.modifiedAt
        )
    }

    private static func attributes(of url: URL) -> (size: Int?, modifiedAt: Date?)? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
        return (attributes[.size] as? Int, attributes[.modificationDate] as? Date)
    }

    private func withFile<T>(_ source: Source, _ body: (URL) -> T?) -> T? {
        guard let url = PDFModelData.secureURL(from: source.bookmarkData) else { return nil }
        defer { url.stopAccessingSecurityScopedResource() }
        return body(url)
    }

    private func remember(_ image: UIImage, for key: NSString) {
        images.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * image.scale * image.scale) * 4)
    }

    private func removeCovers(_ id: String) {
        for bucket in Self.bucketWidths {
            images.removeObject(forKey: imageKey(id, bucket))
            try? FileManager.default.removeItem(at: coverURL(id, bucket))
        }
    }

    private func anyCoverOnDisk(_ id: String) -> UIImage? {
        Self.bucketWidths.reversed().lazy.compactMap { UIImage(contentsOfFile: self.coverURL(id, $0).path) }.first
    }

    private func imageKey(_ id: String, _ bucket: Int) -> NSString { "\(id)-\(bucket)" as NSString }
    private func infoURL(_ id: String) -> URL { directory.appending(path: "\(id).json") }
    private func coverURL(_ id: String, _ bucket: Int) -> URL { directory.appending(path: "\(id)-\(bucket).jpg") }
}

private final class CoverOperation: Operation, @unchecked Sendable {
    private(set) var cover: ThumbnailStore.Cover?
    private let load: () -> ThumbnailStore.Cover

    init(load: @escaping () -> ThumbnailStore.Cover) {
        self.load = load
    }

    override func main() {
        if !isCancelled { cover = load() }
    }
}
