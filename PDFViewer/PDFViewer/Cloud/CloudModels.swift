//
//  CloudModels.swift
//  PDFViewer
//
//  Step 2 — Data-transfer types for the iCloud sync feature.
//  These are plain value types shared by the cloud engine, the coordinator,
//  and the UI. Nothing here touches existing app types.
//

import Foundation
import UIKit

// MARK: - Package Manifest

/// Metadata stored as `manifest.json` inside each `<cloudFileName>.pdfdoc`
/// package. Drives browse-list display and last-writer-wins conflict handling.
struct CloudDocumentManifest: Codable, Hashable {
    /// Bump if the on-disk package layout ever changes.
    var schemaVersion: Int
    /// Package folder name (without extension). Deterministically equal to
    /// `originalKey` so the same document de-dupes across devices.
    var cloudFileName: String
    /// The local `PDFEntity.key` this document originated from.
    var originalKey: String
    var title: String?
    var author: String?
    var pageCount: Int
    var lastOpenedPage: Int
    var hasAnnotations: Bool
    var updatedAt: Date

    static let currentSchemaVersion = 1
}

// MARK: - Browse List Item

/// A document available in iCloud, as surfaced to the browse UI.
/// Thumbnail is carried as `Data` (JPEG) to stay `Hashable`/value-typed; the
/// view builds a `UIImage` on demand.
struct RemotePDFItem: Identifiable, Hashable {
    var id: String { cloudFileName }
    let cloudFileName: String
    let title: String
    let author: String?
    let pageCount: Int
    let hasAnnotations: Bool
    let updatedAt: Date?
    let fileSizeBytes: Int64?
    let thumbnailData: Data?

    var thumbnail: UIImage? {
        guard let thumbnailData else { return nil }
        return UIImage(data: thumbnailData)
    }
}

// MARK: - Download Result

/// The outcome of downloading a package: the manifest plus a **temporary**
/// local copy of the PDF and the verbatim annotation bytes. The coordinator is
/// responsible for copying the PDF into the app sandbox before use.
struct DownloadedDocument {
    let manifest: CloudDocumentManifest
    let localPDFURL: URL
    let annotationData: Data?
}

// MARK: - Upload Request

/// A fully-prepared upload payload. Built by the coordinator (which reads the
/// PDF bytes + freshest annotation data) and consumed by the cloud engine.
struct CloudUploadRequest {
    let cloudFileName: String
    let pdfData: Data
    let annotationData: Data?
    let thumbnailData: Data?
    let manifest: CloudDocumentManifest
}

// MARK: - Progress

/// Coarse progress for an in-flight upload/download.
struct CloudSyncProgress {
    enum State: Equatable {
        case preparing
        case uploading
        case downloading
        case completed
    }
    let state: State
    let fractionCompleted: Double
    var cloudFileName: String?

    static func done(_ cloudFileName: String?) -> CloudSyncProgress {
        CloudSyncProgress(state: .completed, fractionCompleted: 1, cloudFileName: cloudFileName)
    }
}

// MARK: - Local sync state (mirrors the optional Core Data columns)

/// Snapshot of the cloud-tracking columns for a local `PDFEntity`.
struct CloudLocalState: Hashable {
    let cloudFileName: String?
    let syncState: String?
    let remoteUpdatedAt: Date?
}

/// Values used in `PDFEntity.syncState`.
enum CloudSyncState {
    static let uploaded = "uploaded"
    static let modified = "modified"
}

// MARK: - Errors

enum CloudSyncError: LocalizedError {
    case iCloudUnavailable
    case containerUnavailable
    case fileReadFailed
    case fileWriteFailed
    case documentNotFound
    case coordinationFailed(String)

    var errorDescription: String? {
        switch self {
        case .iCloudUnavailable:
            return "iCloud is not available. Sign in to iCloud in Settings and try again."
        case .containerUnavailable:
            return "Couldn't reach the app's iCloud folder."
        case .fileReadFailed:
            return "Couldn't read the document."
        case .fileWriteFailed:
            return "Couldn't write the document."
        case .documentNotFound:
            return "That document is no longer in iCloud."
        case let .coordinationFailed(message):
            return message
        }
    }
}
