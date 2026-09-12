//
//  PDFListView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 4/4/25.
//

import SwiftUI

enum PDFNavigationRoute: Hashable {
    case viewer(PDFModelData)
    case settings
}

struct PDFListView: View {
    @StateObject private var viewModel: PDFListViewModel
    @StateObject private var subscriptionVM = SubscriptionPlanViewModel()
    @StateObject private var cloudSyncVM: CloudSyncViewModel
    @State private var showFilePicker = false
    @State private var navigationPath = NavigationPath()
    @AppStorage("libraryLayoutMode") private var layoutModeRaw = LibraryLayoutMode.list.rawValue

    init() {
        let store = try? PDFLocalDataStore()
        let repo = PDFLocalRepositoryImpl(store: store!)

        let listVM = PDFListViewModel(repository: repo)
        listVM.cloudMetadataStore = store
        _viewModel = StateObject(wrappedValue: listVM)

        let cloudRepository = CloudPDFRepository(documentsURLProvider: {
            CloudAvailabilityService.shared.currentDocumentsURL()
        })
        let coordinator = CloudSyncCoordinator(
            cloudRepository: cloudRepository,
            localRepository: repo,
            metadataStore: store!
        )
        _cloudSyncVM = StateObject(wrappedValue: CloudSyncViewModel(coordinator: coordinator))
    }

    @State private var showCreateFolderAlert = false
    @State private var newFolderName = ""
    @State private var pdfToMove: PDFModelData?
    @State private var showMoveToFolderSheet = false
    @State private var showMultiDeleteConfirmation = false

    private var layoutMode: Binding<LibraryLayoutMode> {
        Binding(
            get: { LibraryLayoutMode(rawValue: layoutModeRaw) ?? .list },
            set: { layoutModeRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if viewModel.isLoading {
                        ProgressView()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        PDFListContentView(
                            viewModel: viewModel,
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
                            onCreateFolder: {
                                if subscriptionVM.canCreateMoreFolders(currentCount: viewModel.folders.count) {
                                    newFolderName = ""
                                    showCreateFolderAlert = true
                                } else {
                                    subscriptionVM.showPremiumAlert(message: subscriptionVM.folderLimitWarning(currentCount: viewModel.folders.count) ?? "")
                                }
                            },
                            onImport: {
                                if subscriptionVM.canImportMorePDFs(currentCount: viewModel.allPdfModels.count) {
                                    showFilePicker = true
                                } else {
                                    subscriptionVM.showPremiumAlert(message: subscriptionVM.pdfImportLimitWarning(currentCount: viewModel.allPdfModels.count) ?? "")
                                }
                            },
                            onFavoriteRestricted: {
                                subscriptionVM.showPremiumAlert(message: subscriptionVM.favoriteRestrictedMessage)
                            }
                        )
                    }
                }

                if let lastOpened = viewModel.lastOpenedPdf {
                    Button(action: {
                        AppHaptics.light()
                        navigationPath.append(PDFNavigationRoute.viewer(lastOpened))
                    }) {
                        Image(systemName: AppImages.book)
                            .font(AppFonts.iconLarge)
                            .foregroundColor(AppColors.onPrimary)
                            .frame(width: AppSpacing.fabSize, height: AppSpacing.fabSize)
                            .background(
                                Circle()
                                    .fill(LinearGradient(
                                        colors: AppColors.primaryGradient,
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ))
                            )
                            .appShadowMedium()
                    }
                    .buttonStyle(AppPressableStyle())
                    .padding(.trailing, AppSpacing.lg)
                    .padding(.bottom, viewModel.isMultiSelectMode ? 100 : AppSpacing.xxl)
                    .transition(AppAnimations.fadeScale)
                }

                if let message = activeToast {
                    VStack {
                        Spacer()
                        AppToast(message: message)
                            .padding(.bottom, viewModel.isMultiSelectMode ? 100 : AppSpacing.xxxl)
                    }
                    .frame(maxWidth: .infinity)
                    .transition(AppAnimations.slideUp)
                    .zIndex(100)
                }
            }
            .animation(AppAnimations.smoothSpring, value: activeToast)
            .animation(AppAnimations.smoothSpring, value: viewModel.lastOpenedPdf?.key)
            .animation(AppAnimations.smoothSpring, value: layoutModeRaw)
            .background(AppColors.background.ignoresSafeArea())
            .hiddenNavigationChrome()
            .navigationDestination(for: PDFNavigationRoute.self) { route in
                switch route {
                case let .viewer(pdf):
                    PDFViewerView(pdfFile: pdf)
                case .settings:
                    SettingsView()
                }
            }
            .sheet(isPresented: $showFilePicker) {
                DocumentPickerRepresentable(mode: .file) { [weak viewModel] urls in
                    viewModel?.importPDFsAndForget(urls: urls)
                }
            }
            .sheet(isPresented: $viewModel.isShowingImportProgress) {
                if let importVM = viewModel.importViewModel {
                    PDFImportView(viewModel: importVM)
                }
            }
            .onAppear {
                viewModel.onViewAppear()
            }
            .alert(AppStrings.Folders.newFolderTitle, isPresented: $showCreateFolderAlert) {
                TextField(AppStrings.Folders.folderNamePlaceholder, text: $newFolderName)
                Button(AppStrings.Navigation.cancel, role: .cancel) { }
                Button(AppStrings.Navigation.create) {
                    if !newFolderName.isEmpty {
                        viewModel.createFolder(title: newFolderName)
                    }
                }
            }
            .sheet(isPresented: $showMoveToFolderSheet) {
                NavigationStack {
                    List {
                        Button(AppStrings.Folders.noFolder) {
                            if viewModel.isMultiSelectMode {
                                viewModel.moveSelectedPDFs(to: nil)
                            } else if let pdf = pdfToMove {
                                viewModel.movePDF(pdf, to: nil)
                            }
                            showMoveToFolderSheet = false
                        }
                        ForEach(viewModel.folders) { folder in
                            Button(folder.title) {
                                if viewModel.isMultiSelectMode {
                                    viewModel.moveSelectedPDFs(to: folder)
                                } else if let pdf = pdfToMove {
                                    viewModel.movePDF(pdf, to: folder)
                                }
                                showMoveToFolderSheet = false
                            }
                        }
                    }
                    .navigationTitle(AppStrings.Folders.moveToFolder)
                    .navigationBarTitleDisplayMode(.inline)
                    .solidNavigationChrome()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(AppStrings.Navigation.close) { showMoveToFolderSheet = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .safeAreaInset(edge: .bottom) {
                if viewModel.isMultiSelectMode {
                    LibraryMultiSelectBar(
                        isDeleteDisabled: viewModel.selectedPDFKeys.isEmpty,
                        onDelete: { showMultiDeleteConfirmation = true },
                        onUpload: { uploadSelectedToCloud() },
                        onMove: { showMoveToFolderSheet = true }
                    )
                    .transition(AppAnimations.slideUp)
                }
            }
            .animation(AppAnimations.smoothSpring, value: viewModel.isMultiSelectMode)
            .alert(AppStrings.Actions.deleteSelectedPDFs, isPresented: $showMultiDeleteConfirmation) {
                Button(AppStrings.Navigation.cancel, role: .cancel) { }
                Button(AppStrings.Actions.delete, role: .destructive) {
                    viewModel.deleteSelectedPDFs()
                }
            } message: {
                Text(AppStrings.Confirmation.deleteMultipleConfirmation(count: viewModel.selectedPDFKeys.count))
            }
            .premiumFeatureAlert(
                isPresented: $subscriptionVM.isShowingPremiumAlert,
                title: subscriptionVM.premiumAlertTitle,
                message: subscriptionVM.premiumAlertMessage
            ) {
                subscriptionVM.isShowingPaywall = true
            }
            .fullScreenCover(isPresented: $subscriptionVM.isShowingPaywall) {
                PlanPage()
            }
        }
    }

    private var activeToast: String? {
        viewModel.toastMessage ?? cloudSyncVM.toastMessage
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

// MARK: - Multi-select bar

private struct LibraryMultiSelectBar: View {
    var isDeleteDisabled: Bool
    var onDelete: () -> Void
    var onUpload: () -> Void
    var onMove: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: AppSpacing.md) {
                multiSelectButton(
                    title: AppStrings.Actions.delete,
                    icon: AppImages.trash,
                    tint: AppColors.error,
                    isDisabled: isDeleteDisabled,
                    action: onDelete
                )
                
                multiSelectButton(
                    title: AppStrings.Cloud.uploadAction,
                    icon: AppImages.cloudUpload,
                    tint: AppColors.primary,
                    isDisabled: isDeleteDisabled,
                    action: onUpload
                )
                
                multiSelectButton(
                    title: AppStrings.Actions.move,
                    icon: AppImages.folderAdd,
                    tint: AppColors.primary,
                    isDisabled: isDeleteDisabled,
                    action: onMove
                )
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .background(AppColors.elevatedSurface)
            .appShadowMedium()
        }
    }
    
    private func multiSelectButton(
        title: String,
        icon: String,
        tint: Color,
        isDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.xxs) {
                AppIconBadge(systemName: icon, tint: tint)
                Text(title)
                    .font(AppFonts.caption)
                    .foregroundColor(isDisabled ? AppColors.inactive : AppColors.textPrimary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(AppPressableStyle())
        .disabled(isDisabled)
    }
}

#Preview {
    NavigationStack {
        PDFListView()
    }
}

struct PDFListContentView: View {
    @ObservedObject var viewModel: PDFListViewModel
    @Binding var layoutMode: LibraryLayoutMode
    var onSelect: (PDFModelData) -> Void
    var onMove: (PDFModelData) -> Void
    var onSettings: () -> Void
    var onCreateFolder: () -> Void
    var onImport: () -> Void
    var onFavoriteRestricted: () -> Void

    @State private var pdfToDelete: PDFModelData?
    @State private var showDeleteConfirmation = false

    private let gridColumns = [
        GridItem(.flexible(), spacing: AppSpacing.sm),
        GridItem(.flexible(), spacing: AppSpacing.sm)
    ]

    var body: some View {
        VStack(spacing: 0) {
            LibraryHeaderView(
                viewModel: viewModel,
                layoutMode: $layoutMode,
                documentCount: viewModel.visiblePdfModels.count,
                isMultiSelectMode: viewModel.isMultiSelectMode,
                onSettings: onSettings,
                onImport: onImport,
                onCreateFolder: onCreateFolder,
                onCancelMultiSelect: { viewModel.exitMultiSelectMode() },
                onToggleSelectAll: {
                    if viewModel.selectedPDFKeys.count == viewModel.visiblePdfModels.count {
                        viewModel.deselectAll()
                    } else {
                        viewModel.selectAll()
                    }
                },
                isAllSelected: viewModel.selectedPDFKeys.count == viewModel.visiblePdfModels.count
                    && !viewModel.visiblePdfModels.isEmpty
            )

            if viewModel.visiblePdfModels.isEmpty {
                PDFListEmptyView(onImport: onImport)
            } else {
                content
            }
        }
        .background(AppColors.background)
        .alert(AppStrings.Actions.deletePDF, isPresented: $showDeleteConfirmation) {
            Button(AppStrings.Navigation.cancel, role: .cancel) {
                pdfToDelete = nil
            }
            Button(AppStrings.Actions.delete, role: .destructive) {
                if let pdf = pdfToDelete,
                   let index = viewModel.visiblePdfModels.firstIndex(where: { $0.key == pdf.key }) {
                    viewModel.deletePdf(indexSet: IndexSet(integer: index))
                }
                pdfToDelete = nil
            }
        } message: {
            if let pdf = pdfToDelete {
                Text(AppStrings.Confirmation.deleteConfirmation(title: pdf.title))
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch layoutMode {
        case .list:
            List {
                ForEach(viewModel.visiblePdfModels, id: \.id) { pdf in
                    pdfRow(pdf)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        case .grid:
            ScrollView {
                LazyVGrid(columns: gridColumns, spacing: AppSpacing.sm) {
                    ForEach(viewModel.visiblePdfModels, id: \.id) { pdf in
                        PDFGridRowContainer(
                            pdf: pdf,
                            viewModel: viewModel,
                            onSelect: onSelect,
                            onMove: onMove,
                            onDelete: { pdf in
                                pdfToDelete = pdf
                                showDeleteConfirmation = true
                            },
                            onToggleFavorite: { toggleFavorite(for: pdf) }
                        )
                    }
                }
                .padding(.horizontal, AppSpacing.listCardInset)
                .padding(.vertical, AppSpacing.sm)
            }
        }
    }

    private func pdfRow(_ pdf: PDFModelData) -> some View {
        PDFListRowContainer(
            pdf: pdf,
            viewModel: viewModel,
            onSelect: onSelect,
            onMove: onMove,
            onDelete: { pdf in
                pdfToDelete = pdf
                showDeleteConfirmation = true
            },
            onToggleFavorite: { toggleFavorite(for: pdf) }
        )
    }

    private func toggleFavorite(for pdf: PDFModelData) {
        if SubscriptionManager.shared.isFavoriteAllowed {
            viewModel.toggleFavorite(for: pdf)
        } else {
            onFavoriteRestricted()
        }
    }
}
