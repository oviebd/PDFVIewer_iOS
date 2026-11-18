//
//  LibraryScreenFactory.swift
//  PDFViewer
//
//  Shared view model factory for phone and iPad library layouts.
//

import SwiftUI

enum LibraryScreenFactory {
    @MainActor
    static func makeViewModels() -> (PDFListViewModel, SubscriptionPlanViewModel, CloudSyncViewModel) {
        let store = try? PDFLocalDataStore()
        let repo = PDFLocalRepositoryImpl(store: store!)

        let listVM = PDFListViewModel(repository: repo)
        listVM.cloudMetadataStore = store

        let cloudRepository = CloudPDFRepository(documentsURLProvider: {
            CloudAvailabilityService.shared.currentDocumentsURL()
        })
        let coordinator = CloudSyncCoordinator(
            cloudRepository: cloudRepository,
            localRepository: repo,
            metadataStore: store!
        )

        return (listVM, SubscriptionPlanViewModel(), CloudSyncViewModel(coordinator: coordinator))
    }
}
