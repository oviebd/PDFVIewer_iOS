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

/// Backward-compatible entry point; delegates to adaptive root layout.
struct PDFListView: View {
    var body: some View {
        AppRootView()
    }
}

#Preview {
    PDFListView()
}

struct PDFListContentView: View {
    @ObservedObject var viewModel: PDFListViewModel
    @Binding var layoutMode: LibraryLayoutMode
    var activePDFKey: String? = nil
    var onSelect: (PDFModelData) -> Void
    var onMove: (PDFModelData) -> Void
    var onSettings: () -> Void
    var onCreateFolder: () -> Void
    var onImport: () -> Void
    var onFavoriteRestricted: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var pdfToDelete: PDFModelData?
    @State private var showDeleteConfirmation = false
    @State private var contentWidth: CGFloat = 0

    private var gridColumns: [GridItem] {
        DeviceLayout.adaptiveGridColumns(
            availableWidth: contentWidth,
            minimumColumns: DeviceLayout.minimumGridColumns(for: horizontalSizeClass)
        )
    }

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
        .trackContentWidth($contentWidth)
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
                            activePDFKey: activePDFKey,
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
            activePDFKey: activePDFKey,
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
