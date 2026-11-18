//
//  LibraryScreenContent.swift
//  PDFViewer
//
//  Shared library body: list/grid, FAB, and toasts.
//

import SwiftUI

struct LibraryScreenContent: View {
    @ObservedObject var viewModel: PDFListViewModel
    @ObservedObject var cloudSyncVM: CloudSyncViewModel
    @Binding var layoutMode: LibraryLayoutMode

    var activePDFKey: String? = nil
    var onSelect: (PDFModelData) -> Void
    var onMove: (PDFModelData) -> Void
    var onSettings: () -> Void
    var onCreateFolder: () -> Void
    var onImport: () -> Void
    var onFavoriteRestricted: () -> Void
    var onResumeLastOpened: (PDFModelData) -> Void

    private var activeToast: String? {
        viewModel.toastMessage ?? cloudSyncVM.toastMessage
    }

    private var bottomInset: CGFloat {
        viewModel.isMultiSelectMode ? AppSpacing.multiSelectBarClearance : AppSpacing.xxl
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if viewModel.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    PDFListContentView(
                        viewModel: viewModel,
                        layoutMode: $layoutMode,
                        activePDFKey: activePDFKey,
                        onSelect: onSelect,
                        onMove: onMove,
                        onSettings: onSettings,
                        onCreateFolder: onCreateFolder,
                        onImport: onImport,
                        onFavoriteRestricted: onFavoriteRestricted
                    )
                }
            }

            if let lastOpened = viewModel.lastOpenedPdf {
                Button(action: {
                    AppHaptics.light()
                    onResumeLastOpened(lastOpened)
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
                .padding(.bottom, bottomInset)
                .transition(AppAnimations.fadeScale)
            }

            if let message = activeToast {
                VStack {
                    Spacer()
                    AppToast(message: message)
                        .padding(.bottom, viewModel.isMultiSelectMode
                            ? AppSpacing.multiSelectBarClearance
                            : AppSpacing.xxxl)
                }
                .frame(maxWidth: .infinity)
                .transition(AppAnimations.slideUp)
                .zIndex(100)
            }
        }
        .animation(AppAnimations.smoothSpring, value: activeToast)
        .animation(AppAnimations.smoothSpring, value: viewModel.lastOpenedPdf?.key)
    }
}
