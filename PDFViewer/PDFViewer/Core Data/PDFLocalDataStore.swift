//
//  PDFLocalDataStore.swift
//  FoodBook
//
//  Created by Habibur Rahman on 21/10/24.
//

import Combine
import CoreData
import Foundation

class PDFLocalDataStore {
    public struct ModelNotFound: Error {
        public let modelName: String
    }

    public struct DataAlreadyExistError: Error {
        public let description: String
    }

    static let modelName = "PDFDataContainer"
    static let model = NSManagedObjectModel(name: modelName, in: Bundle(for: PDFLocalDataStore.self))

    /// The app's single store. Opening a second container on the same file gives each
    /// screen its own stale copy of the data and conflicting saves.
    static let shared: PDFLocalDataStore = {
        do { return try PDFLocalDataStore() } catch { fatalError("Could not open the library: \(error)") }
    }()

    private let container: NSPersistentContainer
    let context: NSManagedObjectContext
    private let documentFiles: DocumentFiles

    init(storeURL: URL? = nil, documentFiles: DocumentFiles = .shared) throws {
        self.documentFiles = documentFiles
        if let storeURL = storeURL {
            // Test
            guard let model = PDFLocalDataStore.model else {
                throw ModelNotFound(modelName: PDFLocalDataStore.modelName)
            }
            container = try NSPersistentContainer.load(name: Self.modelName, model: model, url: storeURL)
            debugPrint("DB>> Stored DB in \(storeURL.absoluteString)")
        } else {
            container = NSPersistentContainer(name: Self.modelName)
            container.loadPersistentStores { _, error in
                if let error = error {
                    debugPrint("Error Loading Core Data - \(error)")
                }
            }
        }
        context = container.newBackgroundContext()
        whereIsMySQLite()
    }

    deinit { cleanUpReferencesToPersistentStores() }

    func insert(pdfDatas: [PDFCoreDataModel]) -> AnyPublisher<Bool, Error> {
        perform { context in
            let fetchRequest: NSFetchRequest<PDFEntity> = PDFEntity.fetchRequest()
            var knownKeys = Set(try context.fetch(fetchRequest).compactMap(\.key))

            let newPDFs = pdfDatas.filter { knownKeys.insert($0.key).inserted }
            do {
                for model in newPDFs {
                    let entity = PDFEntity(context: context)
                    entity.convertFromCoreDataModel(coreData: model)
                    // One save each: Core Data numbers the rows of a joint save in any order,
                    // and "Date added" sorts by those numbers.
                    try context.saveOrRollback()
                }
                return true
            } catch {
                return false
            }
        }
    }

    func retrieve() -> AnyPublisher<[PDFCoreDataModel], Error> {
        perform { context in
            let request: NSFetchRequest<PDFEntity> = PDFEntity.fetchRequest()
            // Row numbers only grow, so this is the order documents were added in.
            let results = try context.fetch(request).sorted { $0.rowNumber < $1.rowNumber }
            return results.map { entityData in
                entityData.toCoreDataModel()
            }
        }
    }

    func retrieve(key: String) -> AnyPublisher<PDFCoreDataModel?, Error> {
        perform { context in
            try Self.pdfEntity(key: key, in: context)?.toCoreDataModel()
        }
    }

    func update(updatedData: PDFCoreDataModel) -> AnyPublisher<PDFCoreDataModel, Error> {
        perform { context in
            guard let entity = try Self.pdfEntity(key: updatedData.key, in: context) else {
                throw NSError(domain: "UpdateError", code: 404)
            }
            entity.convertFromCoreDataModel(coreData: updatedData)
            try context.saveOrRollback()
            return updatedData
        }
    }

    /// Deletes the document together with its saved text and its folder memberships.
    func delete(pdfKey: String) -> AnyPublisher<Bool, Error> {
        perform { context in
            guard let entity = try Self.pdfEntity(key: pdfKey, in: context) else {
                throw NSError(domain: "DeleteError", code: 404)
            }
            context.delete(entity)

            let folderRequest: NSFetchRequest<FolderEntity> = FolderEntity.fetchRequest()
            for folder in try context.fetch(folderRequest) {
                let ids = FolderCoreDataModel.parsePdfIds(folder.pdfIds)
                if ids.contains(pdfKey) {
                    folder.pdfIds = ids.filter { $0 != pdfKey }.joined(separator: ",")
                }
            }

            try context.saveOrRollback()
            self.documentFiles.delete(pdfKey)
            return true
        }
    }

    private static func pdfEntity(key: String, in context: NSManagedObjectContext) throws -> PDFEntity? {
        let request: NSFetchRequest<PDFEntity> = PDFEntity.fetchRequest()
        request.predicate = NSPredicate(format: "key == %@", key)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private static let clearedOldAIIndexKey = "clearedOldAIIndex"

    /// Earlier versions kept every document's text in the library. It lives in its own files now.
    /// The two empty tables stay: taking them out of the data model could keep a library from opening.
    func clearOldAIIndex(defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: Self.clearedOldAIIndexKey) else { return }
        context.perform { [context] in
            do {
                for request in [DocumentChunkEntity.fetchRequest(), DocumentAIIndexEntity.fetchRequest()] as [NSFetchRequest<NSFetchRequestResult>] {
                    try context.execute(NSBatchDeleteRequest(fetchRequest: request))
                }
                defaults.set(true, forKey: Self.clearedOldAIIndexKey)
            } catch {
                debugPrint("Old AI index not cleared, trying again next time: \(error)")
            }
        }
    }

    // MARK: - Folder Operations

    func insertFolders(folders: [FolderCoreDataModel]) -> AnyPublisher<Bool, Error> {
        perform { context in
            folders.forEach { model in
                let entity = FolderEntity(context: context)
                entity.convertFromCoreDataModel(coreData: model)
            }
            return (try? context.saveOrRollback()) != nil
        }
    }

    func retrieveFolders() -> AnyPublisher<[FolderCoreDataModel], Error> {
        perform { context in
            let request: NSFetchRequest<FolderEntity> = FolderEntity.fetchRequest()
            let results = try context.fetch(request)
            return results.map { $0.toCoreDataModel() }
        }
    }

    func updateFolder(updatedData: FolderCoreDataModel) -> AnyPublisher<FolderCoreDataModel, Error> {
        perform { context in
            guard let entity = try Self.folderEntity(id: updatedData.id, in: context) else {
                throw NSError(domain: "UpdateError", code: 404)
            }
            entity.convertFromCoreDataModel(coreData: updatedData)
            try context.saveOrRollback()
            return updatedData
        }
    }

    func deleteFolder(folderId: String) -> AnyPublisher<Bool, Error> {
        perform { context in
            guard let entity = try Self.folderEntity(id: folderId, in: context) else {
                throw NSError(domain: "DeleteError", code: 404)
            }
            context.delete(entity)
            try context.saveOrRollback()
            return true
        }
    }

    private static func folderEntity(id: String, in context: NSManagedObjectContext) throws -> FolderEntity? {
        let request: NSFetchRequest<FolderEntity> = FolderEntity.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", id)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

//    func deleteAllRecordsBatch(for entityName: String) {
//        context.perform {
//            let fetchRequest = NSFetchRequest<NSFetchRequestResult>(entityName: entityName)
//            let deleteRequest = NSBatchDeleteRequest(fetchRequest: fetchRequest)
//            do {
//                try self.context.execute(deleteRequest)
//                try self.context.save()
//            } catch {
//                debugPrint("Failed to batch delete \(entityName): \(error.localizedDescription)")
//            }
//        }
//    }

//    private func perform(_ action: @escaping (NSManagedObjectContext) -> Void) {
//        context.perform { [context] in
//            action(context)
//        }
//    }

    private func cleanUpReferencesToPersistentStores() {
        context.performAndWait {
            let coordinator = self.container.persistentStoreCoordinator
            try? coordinator.persistentStores.forEach(coordinator.remove)
        }
    }

    // MARK: - Private Helpers

    /// Runs the whole action on the context's queue. The work starts immediately and
    /// finishes even if the caller drops its subscription (e.g. a screen being closed).
    private func perform<T>(_ action: @escaping (NSManagedObjectContext) throws -> T) -> AnyPublisher<T, Error> {
        Future { [weak self] promise in
            guard let self = self else {
                promise(.failure(NSError(domain: "PDFLocalDataStore", code: -1, userInfo: [NSLocalizedDescriptionKey: "Self deallocated"])))
                return
            }

            self.context.perform {
                do {
                    let result = try action(self.context)
                    promise(.success(result))
                } catch {
                    promise(.failure(error))
                }
            }
        }
        .eraseToAnyPublisher()
    }

    private func whereIsMySQLite() {
        if let path = NSPersistentContainer.defaultDirectoryURL().path.removingPercentEncoding {
            debugPrint("DB Location: \(path)")
        }
    }
}

extension NSManagedObjectContext {
    /// Without the rollback, one rejected object stays pending and fails every later save.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}

extension PDFEntity {
    static func find(in context: NSManagedObjectContext) throws -> PDFEntity? {
        let request = NSFetchRequest<PDFEntity>(entityName: entity().name!)
        return try context.fetch(request).first
    }

    static func getInstance(in context: NSManagedObjectContext) throws -> PDFEntity {
        let instance = try find(in: context)
        return instance ?? PDFEntity(context: context)
    }
    
    /// The "12" in ".../PDFEntity/p12"
    fileprivate var rowNumber: Int {
        Int(objectID.uriRepresentation().lastPathComponent.dropFirst()) ?? .max
    }

    func toCoreDataModel() -> PDFCoreDataModel {
        return PDFCoreDataModel(key: key ?? "",
                                bookmarkData: bookmarkData,
                                annotationdata: annotationData,
                                isFavourite: isFavourite,
                                lastOpenPage: Int(lastOpenedPage),
                                lastOpenTime: lastOpenTime)
    }
}

extension FolderEntity {
    func toCoreDataModel() -> FolderCoreDataModel {
        return FolderCoreDataModel(id: id ?? "",
                                   title: title ?? "",
                                   pdfIds: FolderCoreDataModel.parsePdfIds(pdfIds),
                                   createdAt: createdAt ?? Date(),
                                   updatedAt: updatedAt ?? Date())
    }

    func convertFromCoreDataModel(coreData: FolderCoreDataModel) {
        self.id = coreData.id
        self.title = coreData.title
        self.pdfIds = coreData.pdfIdsString
        self.createdAt = coreData.createdAt
        self.updatedAt = coreData.updatedAt
    }
}
