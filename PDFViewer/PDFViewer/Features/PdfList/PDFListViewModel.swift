//
//  PDFListViewModel.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 27/4/25.
//

import Combine
import CryptoKit
import Foundation

enum PDFListSelection: Equatable, Hashable {
    case all
    case favorite
    case recent
    case folder(FolderModelData)
    
    var title: String {
        switch self {
        case .all: return AppStrings.PDFList.allDocuments
        case .favorite: return AppStrings.Filters.favorites
        case .recent: return AppStrings.Filters.recent
        case .folder(let folder): return folder.title
        }
    }
    
    var searchPrompt: String {
        if case .folder(let folder) = self { AppStrings.Folders.search(folder.title) } else { AppStrings.PDFList.searchPrompt }
    }

    var isFolder: Bool {
        if case .folder = self { true } else { false }
    }

    var iconName: String {
        switch self {
        case .all: return AppImages.library
        case .favorite: return AppImages.heart
        case .recent: return AppImages.clock
        case .folder: return AppImages.folder
        }
    }
}

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case lastOpened
    case title
    case dateAdded

    static let storageKey = "librarySortOrder"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lastOpened: return AppStrings.PDFList.sortLastOpened
        case .title: return AppStrings.PDFList.sortTitle
        case .dateAdded: return AppStrings.PDFList.sortDateAdded
        }
    }

    /// Expects documents in the order they were added.
    func sorted(_ models: [PDFModelData]) -> [PDFModelData] {
        let newestFirst = Array(models.reversed())
        switch self {
        case .lastOpened:
            return newestFirst.sorted { $0.lastOpenTime ?? .distantPast > $1.lastOpenTime ?? .distantPast }
        case .title:
            return newestFirst.sorted { $0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending }
        case .dateAdded:
            return newestFirst
        }
    }
}

final class PDFListViewModel: ObservableObject {
    
    @Published var currentSelection: PDFListSelection = .all
    /// Every document, in the order they were added.
    @Published var allPdfModels: [PDFModelData] = []
    @Published var visiblePdfModels: [PDFModelData] = []
    @Published var folders: [FolderModelData] = []
    
    @Published var importViewModel: PDFImportViewModel?
    @Published var isShowingImportProgress = false
    @Published var searchText: String = ""

    @Published var sortOrder = LibrarySortOrder(
        rawValue: UserDefaults.standard.string(forKey: LibrarySortOrder.storageKey) ?? ""
    ) ?? .lastOpened {
        didSet {
            UserDefaults.standard.set(sortOrder.rawValue, forKey: LibrarySortOrder.storageKey)
            applySelection()
        }
    }

    @Published var isMultiSelectMode: Bool = false
    @Published var selectedPDFKeys: Set<String> = []

    /// Keys of documents that have been backed up to iCloud (drives row badge).
    @Published var uploadedKeys: Set<String> = []

    /// Optional, property-injected source of cloud sync metadata. Nil in tests
    /// and any context that doesn't wire up iCloud — all cloud code no-ops then.
    var cloudMetadataStore: CloudSyncMetadataProviding?

    private var repository: PDFRepositoryProtocol
    private var cancellables = Set<AnyCancellable>()

    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var toastMessage: String?

    init(repository: PDFRepositoryProtocol) {
        self.repository = repository
        loadFolders()

        $searchText
            .dropFirst()
            .sink { [weak self] _ in
                self?.applySelection()
            }
            .store(in: &cancellables)

        // Reload when a cloud import/upload changes the library from elsewhere.
        NotificationCenter.default.publisher(for: .pdfLibraryDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reloadLibrary()
            }
            .store(in: &cancellables)
    }

    func loadFolders() {
        repository.retrieveFolders()
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] folders in
                guard let self else { return }
                self.folders = folders.sorted { $0.createdAt < $1.createdAt }
                // Reloading creates new folder objects; keep the open folder pointing at the fresh one.
                if case .folder(let selected) = self.currentSelection,
                   let reloaded = folders.first(where: { $0.id == selected.id }) {
                    self.currentSelection = .folder(reloaded)
                    self.applySelection()
                }
            })
            .store(in: &cancellables)
    }

    /// What is in a folder, without documents that are gone.
    func documents(in folder: FolderModelData) -> [PDFModelData] {
        let keys = Set(folder.pdfIds)
        return allPdfModels.filter { keys.contains($0.key) }
    }

    func createFolder(title: String, containing pdfs: [PDFModelData] = []) {
        pdfs.forEach(takeOutOfFolders)
        let newFolder = FolderModelData(title: title, pdfIds: pdfs.map(\.key))
        if !pdfs.isEmpty { showToast(AppStrings.Folders.moved(pdfs, to: newFolder)) }
        repository.insertFolders(folders: [newFolder])
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] success in
                if success {
                    self?.loadFolders()
                }
            })
            .store(in: &cancellables)
    }

    func renameFolder(_ folder: FolderModelData, newTitle: String) {
        folder.title = newTitle
        updateFolder(folder)
    }

    func updateFolder(_ folder: FolderModelData) {
        folder.updatedAt = Date()
        repository.updateFolder(updatedFolder: folder)
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] _ in
                self?.loadFolders()
            })
            .store(in: &cancellables)
    }

    func deleteFolder(_ folder: FolderModelData) {
        repository.deleteFolder(folderId: folder.id)
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] success in
                guard let self, success else { return }
                if case .folder(let selected) = self.currentSelection, selected.id == folder.id {
                    self.updateSelection(.all)
                }
                self.loadFolders()
            })
            .store(in: &cancellables)
    }

    func selectFolder(_ folder: FolderModelData?) {
        if let folder = folder {
            currentSelection = .folder(folder)
        } else {
            currentSelection = .all
        }
        applySelection()
    }

    func movePDF(_ pdf: PDFModelData, to folder: FolderModelData?) {
        movePDFs([pdf], to: folder)
    }

    func movePDFs(_ pdfs: [PDFModelData], to folder: FolderModelData?) {
        for pdf in pdfs {
            takeOutOfFolders(pdf)

            // Add to new folder
            if let targetFolder = folder {
                var updatedPdfIds = targetFolder.pdfIds
                if !updatedPdfIds.contains(pdf.key) {
                    updatedPdfIds.append(pdf.key)
                    targetFolder.pdfIds = updatedPdfIds
                    updateFolder(targetFolder)
                }
            }
        }
        
        // Immediate list update
        applySelection()
        
        showToast(AppStrings.Folders.moved(pdfs, to: folder))
    }

    private func takeOutOfFolders(_ pdf: PDFModelData) {
        for folder in folders where folder.pdfIds.contains(pdf.key) {
            folder.pdfIds.removeAll { $0 == pdf.key }
            updateFolder(folder)
        }
    }

    private func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            if self?.toastMessage == message { self?.toastMessage = nil }
        }
    }

    private var isLoaded = false

    func onViewAppear() {
        if !isLoaded {
            loadPDFsAndMarkLoaded()
        } else {
            refreshList()
        }
        refreshCloudBadges()
    }
    
    func refreshList() {
        // Re-apply selection to update sort order (e.g. for "Recent") or filter
        applySelection()
    }

    /// Reflects a document being opened right away ("Opened…" label, Recent order, resume button).
    func markOpened(_ pdf: PDFModelData) {
        pdf.lastOpenTime = Date()
        applySelection()
    }

    func loadPDFs() -> AnyPublisher<[PDFModelData], Error> {
        isLoading = true

        return repository.retrieve()
            .receive(on: DispatchQueue.main)
            .handleEvents(receiveOutput: { [weak self] models in
                self?.allPdfModels = models
                self?.applySelection()
                self?.isLoaded = true
                self?.refreshCloudBadges()
            }, receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case let .failure(error) = completion {
                    self?.errorMessage = error.localizedDescription
                }
            })
            .eraseToAnyPublisher()
    }

    func loadPDFsAndMarkLoaded() {
        loadPDFs()
            .sink(receiveCompletion: { _ in }, receiveValue: { _ in })
            .store(in: &cancellables)
    }

    // MARK: - iCloud badges & external refresh

    /// Re-reads which local documents are backed up to iCloud and updates the
    /// row badges. No-ops when no cloud metadata store is wired up (e.g. tests).
    func refreshCloudBadges() {
        guard let cloudMetadataStore = cloudMetadataStore else { return }
        cloudMetadataStore.fetchCloudStates()
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] states in
                let uploaded = states.compactMap { key, state in
                    state.syncState == CloudSyncState.uploaded ? key : nil
                }
                self?.uploadedKeys = Set(uploaded)
            })
            .store(in: &cancellables)
    }

    /// Reloads the library after an external change (a cloud import/upload)
    /// without flipping the full-screen loading state. Keeps the current
    /// selection and refreshes badges.
    func reloadLibrary() {
        repository.retrieve()
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] models in
                guard let self = self else { return }
                // Keep the objects already on screen: an open viewer shares them with this list.
                let current = Dictionary(self.allPdfModels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
                self.allPdfModels = models.map { model in
                    // A document that was pointed at a new file is a new object.
                    guard let shown = current[model.key], shown.cacheID == model.cacheID else { return model }
                    return shown
                }
                self.applySelection()
                self.refreshCloudBadges()
            })
            .store(in: &cancellables)
    }

    func toggleFavorite(for model: PDFModelData) {
        model.toggleFavorite()
        repository.update(updatedPdfData: model)
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { [weak self] completion in
                if case .failure = completion {
                    model.toggleFavorite()
                    self?.applySelection()
                }
            }, receiveValue: { [weak self] updatedModel in
                self?.UpdatePdfList(updatedModel: updatedModel)
            })
            .store(in: &cancellables)
    }

    private func UpdatePdfList(updatedModel: PDFModelData) {
        if let model = allPdfModels.first(where: { $0.key == updatedModel.key }) {
            // Update in place. Swapping in a copy would leave an open viewer on a different
            // object, and the two would overwrite each other's annotations and favorite flag.
            model.isFavorite = updatedModel.isFavorite
            applySelection()
        }
    }
    
    func importPDFsAndForget(urls: [BookmarkDataClass]) {
        let existingKeys = Set(allPdfModels.map { $0.key })
        let vm = PDFImportViewModel(bookmarkDatas: urls, repository: repository, existingKeys: existingKeys)
        
        vm.onCompletion = { [weak self] newModels in
            guard let self = self else { return }
            
            // Locally update the list
            self.allPdfModels.append(contentsOf: newModels)
            
            // Update folder if needed
            if case .folder(let currentFolder) = self.currentSelection {
                let newKeys = newModels.map { $0.key }
                var updatedPdfIds = currentFolder.pdfIds
                for key in newKeys {
                    if !updatedPdfIds.contains(key) {
                        updatedPdfIds.append(key)
                    }
                }
                currentFolder.pdfIds = updatedPdfIds
                self.updateFolder(currentFolder)
            }
            
            self.applySelection()
        }
        
        self.importViewModel = vm
        self.isShowingImportProgress = true
    }

    func deletePdfs(_ pdfs: [PDFModelData]) {
        for pdf in pdfs {
            repository.delete(pdfKey: pdf.key)
                .receive(on: DispatchQueue.main)
                .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] isSuccess in
                    if isSuccess {
                        ThumbnailStore.shared.remove(pdf.cacheID)
                        DroppedPDFs.removeCopy(of: pdf)
                        self?.visiblePdfModels.removeAll { $0.key == pdf.key }
                        self?.allPdfModels.removeAll { $0.key == pdf.key }
                        self?.loadFolders()
                    }
                })
                .store(in: &cancellables)
        }
    }
    
    deinit{
        cancellables.removeAll()
    }
}

extension PDFListViewModel {
    
    func updateSelection(_ selection: PDFListSelection) {
        currentSelection = selection
        applySelection()
    }

    private func applySelection() {
        let filteredModels: [PDFModelData]
        switch currentSelection {
        case .all:
            filteredModels = allPdfModels
        case .favorite:
            filteredModels = allPdfModels.filter { $0.isFavorite }
        case .recent:
            filteredModels = allPdfModels.filter { $0.lastOpenTime != nil }
        case .folder(let folder):
            filteredModels = allPdfModels.filter { folder.pdfIds.contains($0.key) }
        }

        let sortedModels = (currentSelection == .recent ? .lastOpened : sortOrder).sorted(filteredModels)

        if searchText.isEmpty {
            visiblePdfModels = sortedModels
        } else {
            let query = searchText.lowercased()
            visiblePdfModels = sortedModels.filter { pdf in
                (pdf.title?.lowercased().contains(query) ?? false) ||
                (pdf.author?.lowercased().contains(query) ?? false)
            }
        }
    }
    
    /// Opened documents, newest first.
    var recentlyOpened: [PDFModelData] {
        LibrarySortOrder.lastOpened.sorted(allPdfModels.filter { $0.lastOpenTime != nil })
    }

    /// Points a document whose file went missing at the file the user picked.
    /// Its place, markup and folders stay, because the key does not change.
    func replaceFile(of pdf: PDFModelData, with bookmark: BookmarkDataClass) {
        let located = PDFModelData(key: pdf.key, bookmarkData: bookmark.data, annotationdata: pdf.annotationdata,
                                   isFavorite: pdf.isFavorite, lastOpenedPage: pdf.lastOpenedPage,
                                   lastOpenTime: pdf.lastOpenTime, readsFile: true)
        guard located.isReadable else {
            showToast(AppStrings.Import.unreadable)
            return
        }
        repository.update(updatedPdfData: located)
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in }, receiveValue: { [weak self] _ in
                ThumbnailStore.shared.remove(pdf.cacheID)
                self?.reloadLibrary()
            })
            .store(in: &cancellables)
    }

    // MARK: - Multi-Select Actions

    func enterMultiSelectMode(with pdfKey: String? = nil) {
        isMultiSelectMode = true
        selectedPDFKeys.removeAll()
        if let key = pdfKey {
            selectedPDFKeys.insert(key)
        }
    }

    func exitMultiSelectMode() {
        isMultiSelectMode = false
        selectedPDFKeys.removeAll()
    }

    func toggleSelection(for pdfKey: String) {
        if selectedPDFKeys.contains(pdfKey) {
            selectedPDFKeys.remove(pdfKey)
        } else {
            selectedPDFKeys.insert(pdfKey)
        }
    }

    func selectAll() {
        let allVisibleKeys = visiblePdfModels.map { $0.key }
        selectedPDFKeys = Set(allVisibleKeys)
    }

    func deselectAll() {
        selectedPDFKeys.removeAll()
    }

    func deleteSelectedPDFs() {
        let pdfsToDelete = visiblePdfModels.filter { selectedPDFKeys.contains($0.key) }
        deletePdfs(pdfsToDelete)
        exitMultiSelectMode()
    }

    func moveSelectedPDFs(to folder: FolderModelData?) {
        let pdfsToMove = visiblePdfModels.filter { selectedPDFKeys.contains($0.key) }
        movePDFs(pdfsToMove, to: folder)
        exitMultiSelectMode()
    }
}

extension PDFModelData {
    func toggleFavorite() {
        return isFavorite.toggle()
    }
}


