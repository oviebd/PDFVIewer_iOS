//
//  LibraryController.swift
//  PDFViewer
//
//  Everything you can do in the library, shared by the iPhone and iPad layouts:
//  opening, importing, folders, moving, backing up and deleting.
//

import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class LibraryController: ObservableObject {
    enum Destination: Hashable {
        case settings
        case backup
    }

    let library: PDFListViewModel
    let plan: SubscriptionPlanViewModel
    let cloud: CloudSyncViewModel

    /// Screens on top of the library. iPad shows the last one beside the sidebar.
    @Published var path: [Destination] = []

    @Published private(set) var openDocument: PDFModelData?
    /// Where the tapped cover was on screen, so the page can grow out of it.
    private(set) var openedFrom: CGRect?

    @Published var isPickingFiles = false
    /// Picked PDFs that did not fit in the free library, reported once the import is over.
    private var pdfsLeftOut = 0
    @Published var isNamingFolder = false
    @Published var folderName = ""
    @Published private(set) var folderToRename: FolderModelData?
    @Published var folderToDelete: FolderModelData?
    @Published var pdfsToMove: [PDFModelData] = []
    /// Documents that go into the folder being named.
    private var pdfsForNewFolder: [PDFModelData] = []
    @Published var pdfsToDelete: [PDFModelData] = []
    @Published var missingPDF: PDFModelData?
    @Published var isLocatingFile = false
    private var pdfToLocate: PDFModelData?

    init(library: PDFListViewModel, plan: SubscriptionPlanViewModel, cloud: CloudSyncViewModel) {
        self.library = library
        self.plan = plan
        self.cloud = cloud
    }

    static func make() -> LibraryController {
        let store = PDFLocalDataStore.shared
        let library = PDFListViewModel(repository: PDFLocalRepositoryImpl(store: store))
        library.cloudMetadataStore = store
        return LibraryController(library: library, plan: SubscriptionPlanViewModel(),
                                 cloud: CloudSyncViewModel(coordinator: .makeDefault()))
    }

    // MARK: - Opening

    func open(_ pdf: PDFModelData, from frame: CGRect? = nil) {
        guard pdf.fileExists else {
            missingPDF = pdf
            return
        }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        openedFrom = frame
        openDocument = pdf
        library.markOpened(pdf)
    }

    func closeDocument() {
        openDocument = nil
        library.refreshList() // progress and order may have changed
    }

    func show(_ collection: PDFListSelection) {
        path = []
        library.updateSelection(collection)
    }

    // MARK: - Importing

    func startImport() {
        guard plan.canImportMorePDFs(currentCount: library.allPdfModels.count) else {
            plan.explain(.pdfs)
            return
        }
        isPickingFiles = true
    }

    func importFiles(_ files: [BookmarkDataClass]) {
        guard !files.isEmpty else { return }
        path = []
        let allowed = filesThatFit(files)
        pdfsLeftOut = files.count - allowed.count
        guard !allowed.isEmpty else {
            explainPDFsLeftOut()
            return
        }
        library.importPDFsAndForget(urls: allowed)
    }

    /// The first files there is room for. Files already in the library take no room.
    private func filesThatFit(_ files: [BookmarkDataClass]) -> [BookmarkDataClass] {
        var room = plan.remainingPDFs(currentCount: library.allPdfModels.count)
        var knownKeys = Set(library.allPdfModels.map(\.key))
        return files.filter { file in
            if knownKeys.contains(file.key) { return true }
            guard room > 0 else { return false }
            room -= 1
            knownKeys.insert(file.key)
            return true
        }
    }

    /// The import sheet has closed. An alert can't be shown while it is still up.
    func importSheetClosed() {
        if library.importViewModel?.isCancelled == true { pdfsLeftOut = 0 }
        explainPDFsLeftOut()
    }

    private func explainPDFsLeftOut() {
        guard pdfsLeftOut > 0 else { return }
        plan.explain(.pdfsLeftOut(pdfsLeftOut))
        pdfsLeftOut = 0
    }

    /// PDFs dragged in from Files or another app.
    func importDropped(_ providers: [NSItemProvider]) -> Bool {
        guard plan.canImportMorePDFs(currentCount: library.allPdfModels.count) else {
            plan.explain(.pdfs)
            return false
        }
        Task { importFiles(await DroppedPDFs.bookmarks(from: providers)) }
        return true
    }

    func locateMissingFile() {
        pdfToLocate = missingPDF
        isLocatingFile = true
    }

    func finishLocating(_ files: [BookmarkDataClass]) {
        if let pdfToLocate, let file = files.first {
            library.replaceFile(of: pdfToLocate, with: file)
        }
        pdfToLocate = nil
    }

    // MARK: - Folders

    func openFolder(_ folder: FolderModelData) {
        library.searchText = ""
        show(.folder(folder))
    }

    func closeFolder() {
        library.searchText = ""
        show(.all)
    }

    func startNewFolder() { startNewFolder(for: []) }

    /// Puts the documents in the folder as soon as it has a name.
    func startNewFolder(for pdfs: [PDFModelData]) {
        pdfsToMove = [] // closes the sheet this can start from
        pdfsForNewFolder = pdfs
        guard plan.canCreateMoreFolders(currentCount: library.folders.count) else {
            plan.explain(.folders)
            return
        }
        folderToRename = nil
        folderName = ""
        isNamingFolder = true
    }

    func startRenaming(_ folder: FolderModelData) {
        folderToRename = folder
        folderName = folder.title
        isNamingFolder = true
    }

    func saveFolderName() {
        let name = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if let folderToRename {
            library.renameFolder(folderToRename, newTitle: name)
        } else {
            library.createFolder(title: name, containing: pdfsForNewFolder)
            if !pdfsForNewFolder.isEmpty { library.exitMultiSelectMode() }
            pdfsForNewFolder = []
        }
    }

    func move(to folder: FolderModelData?) {
        library.movePDFs(pdfsToMove, to: folder)
        pdfsToMove = []
        library.exitMultiSelectMode()
    }

    /// A cover dropped on a folder. Dragging one of several selected covers moves them all.
    func moveDropped(_ key: String, to folder: FolderModelData) {
        let keys = library.selectedPDFKeys.contains(key) ? library.selectedPDFKeys : [key]
        let pdfs = library.allPdfModels.filter { keys.contains($0.key) }
        guard !pdfs.isEmpty else { return }
        library.movePDFs(pdfs, to: folder)
        library.exitMultiSelectMode()
    }

    // MARK: - Backing up and deleting

    /// Goes to the library, ready to select what to back up.
    func chooseBackups() {
        show(.all)
        library.enterMultiSelectMode()
    }

    func backUp(_ pdfs: [PDFModelData]) {
        guard SubscriptionManager.shared.isCloudBackupAllowed else {
            plan.explain(.backup)
            return
        }
        guard !pdfs.isEmpty else { return }
        cloud.upload(models: pdfs)
        library.exitMultiSelectMode()
    }

    func deleteConfirmed() {
        library.deletePdfs(pdfsToDelete)
        pdfsToDelete = []
        library.exitMultiSelectMode()
    }
}

/// Turns dropped files into bookmarks, the same thing the file picker returns.
enum DroppedPDFs {
    static func bookmarks(from providers: [NSItemProvider]) async -> [BookmarkDataClass] {
        var result: [BookmarkDataClass] = []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
            if let bookmark = await bookmark(from: provider) { result.append(bookmark) }
        }
        return result
    }

    private static func bookmark(from provider: NSItemProvider) async -> BookmarkDataClass? {
        await withCheckedContinuation { continuation in
            _ = provider.loadInPlaceFileRepresentation(forTypeIdentifier: UTType.pdf.identifier) { url, isInPlace, _ in
                guard let url else { return continuation.resume(returning: nil) }
                continuation.resume(returning: isInPlace ? original(at: url) : try? copy(of: url))
            }
        }
    }

    private static func original(at url: URL) -> BookmarkDataClass? {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = url.toBookmarData() else { return nil }
        return BookmarkDataClass(data: data, key: url.generatePDFKey())
    }

    private static let folderName = "Imported"

    /// Deletes the copy this app made of a dropped file. Files anywhere else are never touched.
    static func removeCopy(of pdf: PDFModelData, in parent: URL = .documentsDirectory) {
        guard let url = pdf.resolveSecureURL() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        let copies = parent.appending(path: folderName, directoryHint: .isDirectory).resolvingSymlinksInPath()
        let folder = url.resolvingSymlinksInPath().deletingLastPathComponent()
        guard folder.deletingLastPathComponent().path == copies.path else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Some apps only lend a temporary copy, which disappears when this returns. Naming the
    /// folder after the contents means dropping the same file twice is seen as a duplicate.
    static func copy(of url: URL, into parent: URL = .documentsDirectory) throws -> BookmarkDataClass? {
        let key = ThumbnailStore.id(key: "", bookmarkData: try Data(contentsOf: url, options: .mappedIfSafe))
        let folder = parent.appending(path: "\(folderName)/\(key.prefix(12))", directoryHint: .isDirectory)
        let destination = folder.appending(path: url.lastPathComponent)
        if !FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: destination)
        }
        return destination.toBookmarData().map { BookmarkDataClass(data: $0, key: key) }
    }
}
