//
//  CloudSyncViewModel.swift
//  PDFViewer
//
//  Step 5 — Drives the iCloud browse/import screen and the library's
//  "Upload to iCloud" action. Premium- and availability-gated.
//

import Combine
import Foundation

@MainActor
final class CloudSyncViewModel: ObservableObject {

    @Published private(set) var remoteItems: [RemotePDFItem] = []
    @Published private(set) var isLoading = false
    /// Why the list of backups could not be loaded.
    @Published private(set) var errorMessage: String?
    /// Why the last backup or import failed.
    @Published var failedAction: String?
    @Published private(set) var isAvailable: Bool
    @Published private(set) var isPremium: Bool

    /// cloudFileNames currently being uploaded or imported (drives spinners).
    @Published private(set) var inFlight: Set<String> = []
    /// originalKeys that already exist locally (imported or uploaded).
    @Published private(set) var localCloudKeys: Set<String> = []
    @Published var toastMessage: String?

    private let coordinator: CloudSyncCoordinator
    private var cancellables = Set<AnyCancellable>()

    init(coordinator: CloudSyncCoordinator) {
        self.coordinator = coordinator
        // Fast sign-in check only; resolving the container blocks, see `refresh()`.
        self.isAvailable = CloudAvailabilityService.shared.isAvailable
        self.isPremium = SubscriptionManager.shared.isCloudBackupAllowed

        SubscriptionManager.shared.$isPremium
            .receive(on: DispatchQueue.main)
            .sink { [weak self] premium in
                self?.isPremium = premium
            }
            .store(in: &cancellables)
    }

    // MARK: - Loading

    func refresh() {
        guard isPremium else {
            remoteItems = []
            return
        }

        isLoading = true
        errorMessage = nil

        DispatchQueue.global(qos: .userInitiated).async { [weak self, coordinator] in
            let available = coordinator.isAvailable()
            DispatchQueue.main.async { self?.loadRemoteItems(available: available) }
        }
    }

    private func loadRemoteItems(available: Bool) {
        isAvailable = available
        guard available else {
            remoteItems = []
            isLoading = false
            return
        }

        Publishers.Zip(coordinator.listRemote(), coordinator.cloudStates())
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { [weak self] completion in
                self?.isLoading = false
                if case let .failure(error) = completion {
                    self?.errorMessage = error.localizedDescription
                }
            }, receiveValue: { [weak self] items, states in
                self?.remoteItems = items.sorted {
                    ($0.updatedAt ?? .distantPast) > ($1.updatedAt ?? .distantPast)
                }
                self?.localCloudKeys = Set(states.keys)
            })
            .store(in: &cancellables)
    }

    func isImported(_ item: RemotePDFItem) -> Bool {
        // cloudFileName == originalKey by construction.
        localCloudKeys.contains(item.cloudFileName)
    }

    func isInFlight(_ item: RemotePDFItem) -> Bool {
        inFlight.contains(item.cloudFileName)
    }

    // MARK: - Import

    func importItem(_ item: RemotePDFItem) {
        guard !inFlight.contains(item.cloudFileName) else { return }
        inFlight.insert(item.cloudFileName)

        coordinator.importDocument(cloudFileName: item.cloudFileName)
            .sink(receiveCompletion: { [weak self] completion in
                self?.inFlight.remove(item.cloudFileName)
                if case let .failure(error) = completion {
                    self?.failedAction = error.localizedDescription
                }
            }, receiveValue: { [weak self] _ in
                self?.localCloudKeys.insert(item.cloudFileName)
                self?.showToast(AppStrings.Cloud.importedTitle(item.title))
                NotificationCenter.default.post(name: .pdfLibraryDidChange, object: nil)
            })
            .store(in: &cancellables)
    }

    // MARK: - Upload

    func upload(models: [PDFModelData]) {
        let pending = models.filter { !inFlight.contains($0.key) }
        guard !pending.isEmpty else { return }

        pending.forEach { inFlight.insert($0.key) }
        showToast(AppStrings.Cloud.uploadingCount(pending.count))

        for model in pending {
            coordinator.upload(model)
                .sink(receiveCompletion: { [weak self] completion in
                    self?.inFlight.remove(model.key)
                    if case let .failure(error) = completion {
                        self?.failedAction = error.localizedDescription
                    } else {
                        self?.showToast(AppStrings.Cloud.uploaded(model.title ?? "PDF"))
                    }
                    // Each completion is a safe, idempotent refresh trigger.
                    NotificationCenter.default.post(name: .pdfLibraryDidChange, object: nil)
                }, receiveValue: { [weak self] _ in
                    self?.localCloudKeys.insert(model.key)
                })
                .store(in: &cancellables)
        }
    }

    // MARK: - Toast

    private var toastWorkItem: DispatchWorkItem?

    private func showToast(_ message: String) {
        toastMessage = message
        toastWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.toastMessage = nil }
        toastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }
}
