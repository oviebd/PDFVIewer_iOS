//
//  PDFGridRowContainer.swift
//  PDFViewer
//
//  Grid item wrapper with gestures and context menu.
//

import SwiftUI

struct PDFGridRowContainer: View {
    let pdf: PDFModelData
    @ObservedObject var viewModel: PDFListViewModel
    var onSelect: (PDFModelData) -> Void
    var onMove: (PDFModelData) -> Void
    var onDelete: (PDFModelData) -> Void
    var onToggleFavorite: () -> Void
    
    @State private var isPressed = false
    
    private var isSelected: Bool {
        viewModel.selectedPDFKeys.contains(pdf.key)
    }
    
    var body: some View {
        PDFGridItemView(
            pdf: pdf,
            isMultiSelectMode: viewModel.isMultiSelectMode,
            isSelected: isSelected,
            isUploadedToCloud: viewModel.uploadedKeys.contains(pdf.key),
            toggleFavorite: onToggleFavorite
        )
        .padding(AppSpacing.sm)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .fill(isSelected ? AppColors.brandSurface : AppColors.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .stroke(
                    isSelected ? AppColors.primary.opacity(0.4) : AppColors.separator.opacity(0.3),
                    lineWidth: isSelected ? AppSpacing.borderNormal : AppSpacing.borderThin
                )
        )
        .appShadowLight()
        .scaleEffect(isPressed ? 0.97 : 1.0)
        .animation(AppAnimations.quickSpring, value: isPressed)
        .contentShape(Rectangle())
        .onTapGesture {
            if viewModel.isMultiSelectMode {
                AppHaptics.selection()
                viewModel.toggleSelection(for: pdf.key)
            } else {
                AppHaptics.light()
                onSelect(pdf)
            }
        }
        .onLongPressGesture {
            if !viewModel.isMultiSelectMode {
                AppHaptics.medium()
                viewModel.enterMultiSelectMode(with: pdf.key)
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !viewModel.isMultiSelectMode {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    isPressed = false
                }
        )
        .contextMenu {
            if !viewModel.isMultiSelectMode {
                Button {
                    onMove(pdf)
                } label: {
                    Label(AppStrings.Actions.move, systemImage: AppImages.folderAdd)
                }
                
                Button(role: .destructive) {
                    onDelete(pdf)
                } label: {
                    Label(AppStrings.Actions.delete, systemImage: AppImages.trash)
                }
            }
        }
    }
}
