//
//  CloudSyncCoordinator.swift
//  PDFViewer
//
//  Step 4 — Bridges the cloud engine to the existing local repository.
//
//  Import:  download package → COPY pdf into the app sandbox → bookmark it →
//           build PDFModelData with the verbatim annotation bytes → existing
//           repository.insert(...) → record cloud state.
//  Upload:  read freshest annotationData from Core Data + PDF bytes → build
//           package request → cloud upload → record cloud state.
//
//  Annotation round-trip: annotation bytes are copied byte-for-byte in both
//  directions and placed into `PDFModelData.annotationdata`, so the existing
//  viewer restores strokes with zero viewer changes.
//
//  Non-breaking: imports create NEW rows via the existing insert path; nothing
//  here mutates existing rows' content beyond the additive cloud columns.
//

import Combine
import Foundation
import UIKit

final class CloudSyncCoordinator {

    private let cloudRepository: CloudPDFRepositoryProtocol
    private let localRepository: PDFRepositoryProtocol
    private let metadataStore: CloudSyncMetadataProviding
    private let workQueue = DispatchQueue(label: "com.pdfviewer.cloud.coordinator", qos: .userInitiated)

    init(
        cloudRepository: CloudPDFRepositoryProtocol,
        localRepository: PDFRepositoryProtocol,
        metadataStore: CloudSyncMetadataProviding
    ) {
        self.cloudRepository = cloudRepository
        self.localRepository = localRepository
        self.metadataStore = metadataStore
    }

    // MARK: - Availability / passthrough reads

    func isAvailable() -> Bool { cloudRepository.isAvailable() }

    func listRemote() -> AnyPublisher<[RemotePDFItem], Error> {
        cloudRepository.listRemote()
    }

    func cloudStates() -> AnyPublisher<[String: CloudLocalState], Error> {
        metadataStore.fetchCloudStates()
    }

    // MARK: - Upload

    func upload(_ model: PDFModelData) -> AnyPublisher<CloudSyncProgress, Error> {
        buildUploadRequest(for: model)
            .flatMap { [cloudRepository, metadataStore] request -> AnyPublisher<CloudSyncProgress, Error> in
                cloudRepository.upload(request)
                    .flatMap { progress -> AnyPublisher<CloudSyncProgress, Error> in
                        metadataStore.setCloudState(
                            key: request.manifest.originalKey,
                            cloudFileName: request.cloudFileName,
                            syncState: CloudSyncState.uploaded,
                            remoteUpdatedAt: request.manifest.updatedAt
                        )
                        .map { _ in progress }
                        .eraseToAnyPublisher()
                    }
                    .eraseToAnyPublisher()
            }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    private func buildUploadRequest(for model: PDFModelData) -> AnyPublisher<CloudUploadRequest, Error> {
        // Pull the freshest annotation bytes straight from Core Data; fall back
        // to the in-memory model if the row can't be read.
        localRepository.getSingleData(pdfKey: model.key)
            .map { $0.annotationdata }
            .catch { _ in Just(model.annotationdata).setFailureType(to: Error.self) }
            .subscribe(on: workQueue)
            .tryMap { annotationData -> CloudUploadRequest in
                guard let url = model.resolveSecureURL() else { throw CloudSyncError.fileReadFailed }
                defer { url.stopAccessingSecurityScopedResource() }

                let pdfData = try Data(contentsOf: url)
                let thumbnailData = ThumbnailStore.shared.coverData(for: model.coverSource)
                let hasAnnotations = (annotationData?.isEmpty == false)

                let manifest = CloudDocumentManifest(
                    schemaVersion: CloudDocumentManifest.currentSchemaVersion,
                    cloudFileName: model.key,
                    originalKey: model.key,
                    title: model.title,
                    author: model.author,
                    pageCount: model.totalPageCount,
                    lastOpenedPage: model.lastOpenedPage,
                    hasAnnotations: hasAnnotations,
                    updatedAt: Date()
                )

                return CloudUploadRequest(
                    cloudFileName: model.key,
                    pdfData: pdfData,
                    annotationData: annotationData,
                    thumbnailData: thumbnailData,
                    manifest: manifest
                )
            }
            .eraseToAnyPublisher()
    }

    // MARK: - Import

    func importDocument(cloudFileName: String) -> AnyPublisher<PDFModelData, Error> {
        cloudRepository.download(cloudFileName: cloudFileName)
            .subscribe(on: workQueue)
            .tryMap { [weak self] downloaded -> PDFModelData in
                guard let self else { throw CloudSyncError.documentNotFound }

                let sandboxURL = try self.copyIntoSandbox(
                    from: downloaded.localPDFURL,
                    cloudFileName: downloaded.manifest.cloudFileName
                )
                // Clean up the temp download copy once it's safely in the sandbox.
                try? FileManager.default.removeItem(at: downloaded.localPDFURL)

                guard let bookmark = sandboxURL.toBookmarData() else {
                    throw CloudSyncError.fileWriteFailed
                }

                // key == originalKey → deterministic de-dup on re-import.
                return PDFModelData(
                    key: downloaded.manifest.originalKey,
                    bookmarkData: bookmark,
                    annotationdata: downloaded.annotationData,
                    isFavorite: false,
                    lastOpenedPage: downloaded.manifest.lastOpenedPage,
                    lastOpenTime: nil
                )
            }
            .flatMap { [localRepository] model -> AnyPublisher<PDFModelData, Error> in
                // Existing insert path; de-dups by key internally.
                localRepository.insert(pdfDatas: [model])
                    .map { _ in model }
                    .eraseToAnyPublisher()
            }
            .flatMap { [metadataStore] model -> AnyPublisher<PDFModelData, Error> in
                metadataStore.setCloudState(
                    key: model.key,
                    cloudFileName: cloudFileName,
                    syncState: CloudSyncState.uploaded,
                    remoteUpdatedAt: Date()
                )
                .map { _ in model }
                .eraseToAnyPublisher()
            }
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    func deleteRemote(cloudFileName: String) -> AnyPublisher<Bool, Error> {
        cloudRepository.deleteRemote(cloudFileName: cloudFileName)
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }

    // MARK: - Sandbox copy (INV4: local working copy immune to iCloud eviction)

    private func copyIntoSandbox(from tempURL: URL, cloudFileName: String) throws -> URL {
        let fm = FileManager.default
        guard let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
            throw CloudSyncError.fileWriteFailed
        }
        let importsDir = documents.appendingPathComponent("CloudImports", isDirectory: true)
        if !fm.fileExists(atPath: importsDir.path) {
            try fm.createDirectory(at: importsDir, withIntermediateDirectories: true)
        }
        let destination = importsDir
            .appendingPathComponent(cloudFileName)
            .appendingPathExtension("pdf")
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.copyItem(at: tempURL, to: destination)
        return destination
    }
}
