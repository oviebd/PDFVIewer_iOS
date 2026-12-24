//
//  CloudSyncMetadataStore.swift
//  PDFViewer
//
//  Step 4 — Cloud-tracking metadata access.
//  Reads/writes ONLY the new optional Core Data columns (cloudFileName,
//  syncState, remoteUpdatedAt) via a dedicated protocol, using KVC so it
//  compiles independently of generated accessors. All existing mappers
//  (toCoreDataModel / convertFromCoreDataModel / insert) are left untouched,
//  so favorite/annotation/page flows can never clobber these fields.
//

import Combine
import CoreData
import Foundation

/// Read/write access to the per-document cloud-sync tracking columns.
protocol CloudSyncMetadataProviding {
    /// Set (or clear) the cloud columns for the row with `key`. Returns `false`
    /// if no matching row exists.
    func setCloudState(
        key: String,
        cloudFileName: String?,
        syncState: String?,
        remoteUpdatedAt: Date?
    ) -> AnyPublisher<Bool, Error>

    /// All rows that carry any cloud state, keyed by `PDFEntity.key`.
    func fetchCloudStates() -> AnyPublisher<[String: CloudLocalState], Error>
}

extension PDFLocalDataStore: CloudSyncMetadataProviding {

    func setCloudState(
        key: String,
        cloudFileName: String?,
        syncState: String?,
        remoteUpdatedAt: Date?
    ) -> AnyPublisher<Bool, Error> {
        performCloud { context in
            let request: NSFetchRequest<PDFEntity> = PDFEntity.fetchRequest()
            request.predicate = NSPredicate(format: "key == %@", key)
            request.fetchLimit = 1
            guard let entity = try context.fetch(request).first else { return false }

            entity.setValue(cloudFileName, forKey: "cloudFileName")
            entity.setValue(syncState, forKey: "syncState")
            entity.setValue(remoteUpdatedAt, forKey: "remoteUpdatedAt")

            if context.hasChanges { try context.saveOrRollback() }
            return true
        }
    }

    func fetchCloudStates() -> AnyPublisher<[String: CloudLocalState], Error> {
        performCloud { context in
            let request: NSFetchRequest<PDFEntity> = PDFEntity.fetchRequest()
            let results = try context.fetch(request)

            var map: [String: CloudLocalState] = [:]
            for entity in results {
                guard let key = entity.key else { continue }
                let cloudFileName = entity.value(forKey: "cloudFileName") as? String
                let syncState = entity.value(forKey: "syncState") as? String
                let remoteUpdatedAt = entity.value(forKey: "remoteUpdatedAt") as? Date
                guard cloudFileName != nil || syncState != nil else { continue }
                map[key] = CloudLocalState(
                    cloudFileName: cloudFileName,
                    syncState: syncState,
                    remoteUpdatedAt: remoteUpdatedAt
                )
            }
            return map
        }
    }

    /// Local mirror of the store's private `perform`, using the internal
    /// `context`. Kept here so the extension stays self-contained.
    private func performCloud<T>(_ action: @escaping (NSManagedObjectContext) throws -> T) -> AnyPublisher<T, Error> {
        Future { [weak self] promise in
            guard let self else {
                promise(.failure(CloudSyncError.fileWriteFailed))
                return
            }
            self.context.perform {
                do { promise(.success(try action(self.context))) }
                catch { promise(.failure(error)) }
            }
        }
        .eraseToAnyPublisher()
    }
}
