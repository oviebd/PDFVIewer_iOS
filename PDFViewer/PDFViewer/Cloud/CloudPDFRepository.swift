//
//  CloudPDFRepository.swift
//  PDFViewer
//
//  Step 3 — The iCloud Drive sync engine.
//  Reads/writes document packages (`<cloudFileName>.pdfdoc/`) inside the app's
//  ubiquity container using NSFileCoordinator. Standalone and fully testable:
//  inject any directory via `documentsURLProvider` (a temp dir in tests).
//
//  Non-breaking: nothing in the existing app references this type.
//

import Combine
import Foundation
import UIKit

// MARK: - Protocol

protocol CloudPDFRepositoryProtocol {
    /// Whether the container can currently be reached.
    func isAvailable() -> Bool
    /// All document packages currently present in the container.
    func listRemote() -> AnyPublisher<[RemotePDFItem], Error>
    /// Write (or replace) a document package.
    func upload(_ request: CloudUploadRequest) -> AnyPublisher<CloudSyncProgress, Error>
    /// Fetch a package's PDF + annotation bytes + manifest to a temp location.
    func download(cloudFileName: String) -> AnyPublisher<DownloadedDocument, Error>
    /// Remove a package from the container.
    func deleteRemote(cloudFileName: String) -> AnyPublisher<Bool, Error>
}

// MARK: - Package layout constants

enum CloudPackage {
    static let packageExtension = "pdfdoc"
    static let pdf = "document.pdf"
    static let annotations = "annotations.dat"
    static let thumbnail = "thumbnail.jpg"
    static let manifest = "manifest.json"
}

// MARK: - Implementation

final class CloudPDFRepository: CloudPDFRepositoryProtocol {

    /// Returns the base directory that holds the packages, or `nil` when
    /// iCloud is unavailable. Injected so tests can point at a temp folder.
    private let documentsURLProvider: () -> URL?
    private let workQueue = DispatchQueue(label: "com.pdfviewer.cloud.repository", qos: .userInitiated)

    init(documentsURLProvider: @escaping () -> URL?) {
        self.documentsURLProvider = documentsURLProvider
    }

    // MARK: Availability

    func isAvailable() -> Bool {
        documentsURLProvider() != nil
    }

    // MARK: List

    func listRemote() -> AnyPublisher<[RemotePDFItem], Error> {
        run { [weak self] in
            guard let self else { return [] }
            guard let base = self.documentsURLProvider() else { throw CloudSyncError.iCloudUnavailable }

            let fm = FileManager.default
            let entries = (try? fm.contentsOfDirectory(
                at: base,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            )) ?? []

            let packages = entries.filter { $0.pathExtension == CloudPackage.packageExtension }

            var items: [RemotePDFItem] = []
            for package in packages {
                // Best-effort: fault the package in from iCloud before reading.
                try? fm.startDownloadingUbiquitousItem(at: package)
                if let item = self.readItem(at: package) {
                    items.append(item)
                }
            }
            return items
        }
    }

    // MARK: Upload

    func upload(_ request: CloudUploadRequest) -> AnyPublisher<CloudSyncProgress, Error> {
        run { [weak self] in
            guard let self else { throw CloudSyncError.fileWriteFailed }
            guard let base = self.documentsURLProvider() else { throw CloudSyncError.iCloudUnavailable }

            let fm = FileManager.default

            // 1. Stage the package in a private temp directory.
            let staging = fm.temporaryDirectory
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
                .appendingPathComponent(request.cloudFileName + "." + CloudPackage.packageExtension, isDirectory: true)
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: staging.deletingLastPathComponent()) }

            try request.pdfData.write(to: staging.appendingPathComponent(CloudPackage.pdf))
            if let annotations = request.annotationData, !annotations.isEmpty {
                try annotations.write(to: staging.appendingPathComponent(CloudPackage.annotations))
            }
            if let thumb = request.thumbnailData, !thumb.isEmpty {
                try thumb.write(to: staging.appendingPathComponent(CloudPackage.thumbnail))
            }
            let manifestData = try Self.encoder.encode(request.manifest)
            try manifestData.write(to: staging.appendingPathComponent(CloudPackage.manifest))

            // 2. Coordinated replace into the container.
            let destination = base.appendingPathComponent(
                request.cloudFileName + "." + CloudPackage.packageExtension,
                isDirectory: true
            )
            try Self.coordinatedWrite(at: destination, options: .forReplacing) { writeURL in
                if fm.fileExists(atPath: writeURL.path) {
                    try fm.removeItem(at: writeURL)
                }
                try fm.copyItem(at: staging, to: writeURL)
            }

            return CloudSyncProgress.done(request.cloudFileName)
        }
    }

    // MARK: Download

    func download(cloudFileName: String) -> AnyPublisher<DownloadedDocument, Error> {
        run { [weak self] in
            guard let self else { throw CloudSyncError.documentNotFound }
            guard let base = self.documentsURLProvider() else { throw CloudSyncError.iCloudUnavailable }

            let fm = FileManager.default
            let package = base.appendingPathComponent(
                cloudFileName + "." + CloudPackage.packageExtension,
                isDirectory: true
            )

            // Ensure the package (and its children) are downloaded locally.
            try? fm.startDownloadingUbiquitousItem(at: package)

            var pdfData: Data?
            var annotationData: Data?
            var manifest: CloudDocumentManifest?

            try Self.coordinatedRead(at: package) { readURL in
                let pdfURL = readURL.appendingPathComponent(CloudPackage.pdf)
                pdfData = try Data(contentsOf: pdfURL)

                let manifestURL = readURL.appendingPathComponent(CloudPackage.manifest)
                if let data = try? Data(contentsOf: manifestURL) {
                    manifest = try? Self.decoder.decode(CloudDocumentManifest.self, from: data)
                }

                let annotationURL = readURL.appendingPathComponent(CloudPackage.annotations)
                if fm.fileExists(atPath: annotationURL.path) {
                    annotationData = try? Data(contentsOf: annotationURL)
                }
            }

            guard let pdfData else { throw CloudSyncError.fileReadFailed }

            // Write the PDF to our own temp file for the coordinator to copy
            // into the sandbox afterwards.
            let tempPDF = fm.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("pdf")
            try pdfData.write(to: tempPDF)

            let resolvedManifest = manifest ?? CloudDocumentManifest(
                schemaVersion: CloudDocumentManifest.currentSchemaVersion,
                cloudFileName: cloudFileName,
                originalKey: cloudFileName,
                title: nil,
                author: nil,
                pageCount: 0,
                lastOpenedPage: 0,
                hasAnnotations: annotationData?.isEmpty == false,
                updatedAt: Date(timeIntervalSince1970: 0)
            )

            return DownloadedDocument(
                manifest: resolvedManifest,
                localPDFURL: tempPDF,
                annotationData: annotationData
            )
        }
    }

    // MARK: Delete

    func deleteRemote(cloudFileName: String) -> AnyPublisher<Bool, Error> {
        run { [weak self] in
            guard let self else { throw CloudSyncError.documentNotFound }
            guard let base = self.documentsURLProvider() else { throw CloudSyncError.iCloudUnavailable }

            let package = base.appendingPathComponent(
                cloudFileName + "." + CloudPackage.packageExtension,
                isDirectory: true
            )
            let fm = FileManager.default
            guard fm.fileExists(atPath: package.path) else { return true }

            try Self.coordinatedWrite(at: package, options: .forDeleting) { writeURL in
                if fm.fileExists(atPath: writeURL.path) {
                    try fm.removeItem(at: writeURL)
                }
            }
            return true
        }
    }

    // MARK: - Reading a single item for the browse list

    private func readItem(at package: URL) -> RemotePDFItem? {
        let fm = FileManager.default
        var manifest: CloudDocumentManifest?
        var thumbnailData: Data?

        try? Self.coordinatedRead(at: package) { readURL in
            let manifestURL = readURL.appendingPathComponent(CloudPackage.manifest)
            if let data = try? Data(contentsOf: manifestURL) {
                manifest = try? Self.decoder.decode(CloudDocumentManifest.self, from: data)
            }
            let thumbURL = readURL.appendingPathComponent(CloudPackage.thumbnail)
            if fm.fileExists(atPath: thumbURL.path) {
                thumbnailData = try? Data(contentsOf: thumbURL)
            }
        }

        let cloudFileName = package.deletingPathExtension().lastPathComponent
        let pdfSize = (try? package
            .appendingPathComponent(CloudPackage.pdf)
            .resourceValues(forKeys: [.fileSizeKey]).fileSize).flatMap { $0 }

        if let manifest {
            return RemotePDFItem(
                cloudFileName: cloudFileName,
                title: manifest.title ?? cloudFileName,
                author: manifest.author,
                pageCount: manifest.pageCount,
                hasAnnotations: manifest.hasAnnotations,
                updatedAt: manifest.updatedAt,
                fileSizeBytes: pdfSize.map(Int64.init),
                thumbnailData: thumbnailData
            )
        }

        // Manifest unreadable (e.g. not yet downloaded) — still surface the item
        // so the user can attempt an import, which will fault it in.
        return RemotePDFItem(
            cloudFileName: cloudFileName,
            title: cloudFileName,
            author: nil,
            pageCount: 0,
            hasAnnotations: false,
            updatedAt: nil,
            fileSizeBytes: pdfSize.map(Int64.init),
            thumbnailData: thumbnailData
        )
    }

    // MARK: - Coordinated I/O helpers

    private static func coordinatedRead(at url: URL, _ body: (URL) throws -> Void) throws {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinatorError: NSError?
        var thrown: Error?
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinatorError) { readURL in
            do { try body(readURL) } catch { thrown = error }
        }
        if let coordinatorError { throw CloudSyncError.coordinationFailed(coordinatorError.localizedDescription) }
        if let thrown { throw thrown }
    }

    private static func coordinatedWrite(
        at url: URL,
        options: NSFileCoordinator.WritingOptions,
        _ body: (URL) throws -> Void
    ) throws {
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinatorError: NSError?
        var thrown: Error?
        coordinator.coordinate(writingItemAt: url, options: options, error: &coordinatorError) { writeURL in
            do { try body(writeURL) } catch { thrown = error }
        }
        if let coordinatorError { throw CloudSyncError.coordinationFailed(coordinatorError.localizedDescription) }
        if let thrown { throw thrown }
    }

    // MARK: - Combine plumbing (mirrors PDFLocalDataStore's Future style)

    private func run<T>(_ action: @escaping () throws -> T) -> AnyPublisher<T, Error> {
        Future<T, Error> { [workQueue] promise in
            workQueue.async {
                do { promise(.success(try action())) }
                catch { promise(.failure(error)) }
            }
        }
        .eraseToAnyPublisher()
    }

    // MARK: - JSON coders (ISO-8601 dates for stable cross-device parsing)

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
