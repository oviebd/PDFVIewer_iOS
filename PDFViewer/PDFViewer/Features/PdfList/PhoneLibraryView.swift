//
//  PhoneLibraryView.swift
//  PDFViewer
//
//  iPhone library layout using NavigationStack push navigation.
//

import SwiftUI

struct PhoneLibraryView: View {
    @ObservedObject var viewModel: PDFListViewModel
    @ObservedObject var subscriptionVM: SubscriptionPlanViewModel
    @ObservedObject var cloudSyncVM: CloudSyncViewModel

    @State private var showFilePicker = false
    @State private var navigationPath = NavigationPath()
    @State private var showCreateFolderAlert = false
    @State private var newFolderName = ""
    @State private var pdfToMove: PDFModelData?
    @State private var showMoveToFolderSheet = false
    @State private var showMultiDeleteConfirmation = false
    @AppStorage("libraryLayoutMode") private var layoutModeRaw = LibraryLayoutMode.list.rawValue

    private var layoutMode: Binding<LibraryLayoutMode> {
        Binding(
            get: { LibraryLayoutMode(rawValue: layoutModeRaw) ?? .list },
            set: { layoutModeRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            libraryBody
                .background(AppColors.background.ignoresSafeArea())
                .hiddenNavigationChrome()
                .onAppear { viewModel.refreshList() } // also runs when returning from the viewer
                .navigationDestination(for: PDFNavigationRoute.self) { route in
                    switch route {
                    case let .viewer(pdf):
                        PDFViewerView(pdfFile: pdf)
                    case .settings:
                        SettingsView()
                    }
                }
        }
        .libraryScreenChrome(
            viewModel: viewModel,
            subscriptionVM: subscriptionVM,
            cloudSyncVM: cloudSyncVM,
            showFilePicker: $showFilePicker,
            showCreateFolderAlert: $showCreateFolderAlert,
            newFolderName: $newFolderName,
            pdfToMove: $pdfToMove,
            showMoveToFolderSheet: $showMoveToFolderSheet,
            showMultiDeleteConfirmation: $showMultiDeleteConfirmation,
            uploadSelectedToCloud: uploadSelectedToCloud
        )
    }

    private var libraryBody: some View {
        LibraryScreenContent(
            viewModel: viewModel,
            cloudSyncVM: cloudSyncVM,
            layoutMode: layoutMode,
            onSelect: { pdf in
                navigationPath.append(PDFNavigationRoute.viewer(pdf))
            },
            onMove: { pdf in
                pdfToMove = pdf
                showMoveToFolderSheet = true
            },
            onSettings: {
                navigationPath.append(PDFNavigationRoute.settings)
            },
            onCreateFolder: handleCreateFolder,
            onImport: handleImport,
            onFavoriteRestricted: {
                subscriptionVM.showPremiumAlert(message: subscriptionVM.favoriteRestrictedMessage)
            },
            onResumeLastOpened: { pdf in
                navigationPath.append(PDFNavigationRoute.viewer(pdf))
            }
        )
        .animation(AppAnimations.smoothSpring, value: layoutModeRaw)
    }

    private func handleCreateFolder() {
        if subscriptionVM.canCreateMoreFolders(currentCount: viewModel.folders.count) {
            newFolderName = ""
            showCreateFolderAlert = true
        } else {
            subscriptionVM.showPremiumAlert(
                message: subscriptionVM.folderLimitWarning(currentCount: viewModel.folders.count) ?? ""
            )
        }
    }

    private func handleImport() {
        if subscriptionVM.canImportMorePDFs(currentCount: viewModel.allPdfModels.count) {
            showFilePicker = true
        } else {
            subscriptionVM.showPremiumAlert(
                message: subscriptionVM.pdfImportLimitWarning(currentCount: viewModel.allPdfModels.count) ?? ""
            )
        }
    }

    private func uploadSelectedToCloud() {
        guard SubscriptionManager.shared.isCloudBackupAllowed else {
            subscriptionVM.showPremiumAlert(message: AppStrings.Cloud.uploadRestricted)
            return
        }
        let selected = viewModel.visiblePdfModels.filter { viewModel.selectedPDFKeys.contains($0.key) }
        guard !selected.isEmpty else { return }
        cloudSyncVM.upload(models: selected)
        viewModel.exitMultiSelectMode()
    }
}
