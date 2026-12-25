//
//  LibraryPresentations.swift
//  PDFViewer
//
//  Sheets, alerts and messages that both library layouts share.
//

import SwiftUI

extension View {
    func libraryPresentations(_ controller: LibraryController) -> some View {
        modifier(LibraryPresentations(controller: controller, library: controller.library,
                                      plan: controller.plan, cloud: controller.cloud))
    }
}

private struct LibraryPresentations: ViewModifier {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    @ObservedObject var plan: SubscriptionPlanViewModel
    @ObservedObject var cloud: CloudSyncViewModel

    func body(content: Content) -> some View {
        content
            .appToast(message: library.toastMessage ?? cloud.toastMessage, bottomPadding: 84)
            .sheet(isPresented: $controller.isPickingFiles) {
                DocumentPickerRepresentable(mode: .file, onPick: controller.importFiles)
                    .ignoresSafeArea()
            }
            .sheet(isPresented: $library.isShowingImportProgress, onDismiss: controller.importSheetClosed) {
                if let importViewModel = library.importViewModel {
                    PDFImportView(viewModel: importViewModel)
                }
            }
            .sheet(isPresented: isNotEmpty($controller.pdfsToMove)) {
                MoveToFolderSheet(controller: controller, library: library)
            }
            .alert(controller.folderToRename == nil ? AppStrings.Folders.newFolderTitle : AppStrings.Folders.renameTitle,
                   isPresented: $controller.isNamingFolder) {
                TextField(AppStrings.Folders.folderNamePlaceholder, text: $controller.folderName)
                Button(AppStrings.Navigation.cancel, role: .cancel) {}
                Button(controller.folderToRename == nil ? AppStrings.Navigation.create : AppStrings.Folders.rename,
                       action: controller.saveFolderName)
            }
            .alert(AppStrings.Folders.deleteTitle, isPresented: isPresent($controller.folderToDelete),
                   presenting: controller.folderToDelete) { folder in
                Button(AppStrings.Navigation.cancel, role: .cancel) {}
                Button(AppStrings.Actions.delete, role: .destructive) { library.deleteFolder(folder) }
            } message: { _ in
                Text(AppStrings.Folders.deleteMessage)
            }
            .alert(AppStrings.Actions.deleteTitle(controller.pdfsToDelete.count),
                   isPresented: isNotEmpty($controller.pdfsToDelete)) {
                Button(AppStrings.Navigation.cancel, role: .cancel) {}
                Button(AppStrings.Actions.delete, role: .destructive, action: controller.deleteConfirmed)
            } message: {
                if !controller.pdfsToDelete.isEmpty {
                    Text(AppStrings.Confirmation.delete(controller.pdfsToDelete))
                }
            }
            .alert(AppStrings.Confirmation.missingTitle, isPresented: isPresent($controller.missingPDF),
                   presenting: controller.missingPDF) { pdf in
                Button(AppStrings.Confirmation.locate, action: controller.locateMissingFile)
                Button(AppStrings.Actions.delete, role: .destructive) { controller.pdfsToDelete = [pdf] }
                Button(AppStrings.Navigation.cancel, role: .cancel) {}
            } message: { _ in
                Text(AppStrings.Confirmation.missingMessage)
            }
            // On its own view: one view can only present one file picker.
            .background {
                Color.clear.sheet(isPresented: $controller.isLocatingFile) {
                    DocumentPickerRepresentable(mode: .file, onPick: controller.finishLocating)
                        .ignoresSafeArea()
                }
            }
            .alert(AppStrings.Cloud.actionFailedTitle, isPresented: isPresent($cloud.failedAction), presenting: cloud.failedAction) { _ in
                Button(AppStrings.Navigation.ok) {}
            } message: {
                Text($0)
            }
            .alert(plan.premiumAlertTitle, isPresented: $plan.isShowingPremiumAlert) {
                Button(AppStrings.Premium.see) { plan.isShowingPaywall = true }
                Button(AppStrings.Premium.notNow, role: .cancel) {}
            } message: {
                Text(plan.premiumAlertMessage)
            }
            .sheet(isPresented: $plan.isShowingPaywall) { PaywallPage() }
    }

    private func isPresent<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }

    private func isNotEmpty<Value>(_ values: Binding<[Value]>) -> Binding<Bool> {
        Binding(get: { !values.wrappedValue.isEmpty }, set: { if !$0 { values.wrappedValue = [] } })
    }
}

