//
//  LibraryScreenChrome.swift
//  PDFViewer
//
//  Shared overlays, sheets, and multi-select bar for library screens.
//

import SwiftUI

struct LibraryMultiSelectBar: View {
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

struct LibraryScreenChrome: ViewModifier {
    @ObservedObject var viewModel: PDFListViewModel
    @ObservedObject var subscriptionVM: SubscriptionPlanViewModel
    @ObservedObject var cloudSyncVM: CloudSyncViewModel

    @Binding var showFilePicker: Bool
    @Binding var showCreateFolderAlert: Bool
    @Binding var newFolderName: String
    @Binding var pdfToMove: PDFModelData?
    @Binding var showMoveToFolderSheet: Bool
    @Binding var showMultiDeleteConfirmation: Bool

    let uploadSelectedToCloud: () -> Void

    func body(content: Content) -> some View {
        content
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
                moveToFolderSheet
            }
            .safeAreaInset(edge: .bottom) {
                if viewModel.isMultiSelectMode {
                    LibraryMultiSelectBar(
                        isDeleteDisabled: viewModel.selectedPDFKeys.isEmpty,
                        onDelete: { showMultiDeleteConfirmation = true },
                        onUpload: uploadSelectedToCloud,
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

    private var moveToFolderSheet: some View {
        NavigationStack {
            List {
                Button(AppStrings.Folders.noFolder) {
                    movePDF(to: nil)
                    showMoveToFolderSheet = false
                }
                ForEach(viewModel.folders) { folder in
                    Button(folder.title) {
                        movePDF(to: folder)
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

    private func movePDF(to folder: FolderModelData?) {
        if viewModel.isMultiSelectMode {
            viewModel.moveSelectedPDFs(to: folder)
        } else if let pdf = pdfToMove {
            viewModel.movePDF(pdf, to: folder)
        }
    }
}

extension View {
    func libraryScreenChrome(
        viewModel: PDFListViewModel,
        subscriptionVM: SubscriptionPlanViewModel,
        cloudSyncVM: CloudSyncViewModel,
        showFilePicker: Binding<Bool>,
        showCreateFolderAlert: Binding<Bool>,
        newFolderName: Binding<String>,
        pdfToMove: Binding<PDFModelData?>,
        showMoveToFolderSheet: Binding<Bool>,
        showMultiDeleteConfirmation: Binding<Bool>,
        uploadSelectedToCloud: @escaping () -> Void
    ) -> some View {
        modifier(
            LibraryScreenChrome(
                viewModel: viewModel,
                subscriptionVM: subscriptionVM,
                cloudSyncVM: cloudSyncVM,
                showFilePicker: showFilePicker,
                showCreateFolderAlert: showCreateFolderAlert,
                newFolderName: newFolderName,
                pdfToMove: pdfToMove,
                showMoveToFolderSheet: showMoveToFolderSheet,
                showMultiDeleteConfirmation: showMultiDeleteConfirmation,
                uploadSelectedToCloud: uploadSelectedToCloud
            )
        )
    }
}
