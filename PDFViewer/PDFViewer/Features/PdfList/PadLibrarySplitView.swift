//
//  PadLibrarySplitView.swift
//  PDFViewer
//
//  iPad library layout using NavigationSplitView with sidebar + detail.
//

import SwiftUI

struct PadLibrarySplitView: View {
    @ObservedObject var viewModel: PDFListViewModel
    @ObservedObject var subscriptionVM: SubscriptionPlanViewModel
    @ObservedObject var cloudSyncVM: CloudSyncViewModel

    @State private var showFilePicker = false
    @State private var sidebarPath = NavigationPath()
    @State private var selectedPDF: PDFModelData?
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
        NavigationSplitView {
            NavigationStack(path: $sidebarPath) {
                libraryBody
                    .background(AppColors.background.ignoresSafeArea())
                    .hiddenNavigationChrome()
                    .navigationDestination(for: PDFNavigationRoute.self) { route in
                        switch route {
                        case .settings:
                            SettingsView()
                        case .viewer:
                            EmptyView()
                        }
                    }
            }
            .navigationSplitViewColumnWidth(
                min: AppSpacing.splitViewMinSidebarWidth,
                ideal: AppSpacing.splitViewMinSidebarWidth + AppSpacing.xxxl
            )
        } detail: {
            detailPane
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
        .onChange(of: viewModel.allPdfModels) { models in
            if let selectedPDF, !models.contains(selectedPDF) {
                self.selectedPDF = nil // the open document was deleted
            }
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        if let pdf = selectedPDF {
            PDFViewerView(pdfFile: pdf, showsBackButton: false)
                .id(pdf.key) // a new viewer (and view model) per document
        } else {
            LibraryDetailPlaceholder()
        }
    }

    private var libraryBody: some View {
        LibraryScreenContent(
            viewModel: viewModel,
            cloudSyncVM: cloudSyncVM,
            layoutMode: layoutMode,
            activePDFKey: selectedPDF?.key,
            onSelect: open,
            onMove: { pdf in
                pdfToMove = pdf
                showMoveToFolderSheet = true
            },
            onSettings: {
                sidebarPath.append(PDFNavigationRoute.settings)
            },
            onCreateFolder: handleCreateFolder,
            onImport: handleImport,
            onFavoriteRestricted: {
                subscriptionVM.showPremiumAlert(message: subscriptionVM.favoriteRestrictedMessage)
            },
            onResumeLastOpened: open
        )
        .animation(AppAnimations.smoothSpring, value: layoutModeRaw)
    }

    private func open(_ pdf: PDFModelData) {
        selectedPDF = pdf
        viewModel.markOpened(pdf)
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
