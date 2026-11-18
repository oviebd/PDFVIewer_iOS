//
//  PDFListRowContainer.swift
//  PDFViewer
//
//  Created by Antigravity
//

import SwiftUI

struct PDFListRowContainer: View {
    let pdf: PDFModelData
    @ObservedObject var viewModel: PDFListViewModel
    var activePDFKey: String? = nil
    var onSelect: (PDFModelData) -> Void
    var onMove: (PDFModelData) -> Void
    var onDelete: (PDFModelData) -> Void
    var onToggleFavorite: () -> Void

    @State private var isPressed = false

    private var isSelected: Bool {
        viewModel.selectedPDFKeys.contains(pdf.key)
    }

    private var isActive: Bool {
        guard let activePDFKey, !viewModel.isMultiSelectMode else { return false }
        return activePDFKey == pdf.key
    }

    private var rowBackgroundColor: Color {
        if isSelected || isActive {
            return AppColors.brandSurface
        }
        return AppColors.cardBackground
    }

    private var rowBorderColor: Color {
        if isSelected || isActive {
            return AppColors.primary.opacity(0.4)
        }
        return AppColors.separator.opacity(0.3)
    }

    var body: some View {
        PDFListItemView(
            pdf: pdf,
            isMultiSelectMode: viewModel.isMultiSelectMode,
            isSelected: isSelected,
            isUploadedToCloud: viewModel.uploadedKeys.contains(pdf.key),
            toggleFavorite: onToggleFavorite
        )
        .padding(AppSpacing.sm)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .fill(rowBackgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .stroke(
                    rowBorderColor,
                    lineWidth: isSelected || isActive ? AppSpacing.borderNormal : AppSpacing.borderThin
                )
        )
        .appShadowLight()
        .scaleEffect(isPressed ? 0.98 : 1.0)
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
        .listRowInsets(EdgeInsets(
            top: AppSpacing.xxs,
            leading: AppSpacing.listCardInset,
            bottom: AppSpacing.xxs,
            trailing: AppSpacing.listCardInset
        ))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !viewModel.isMultiSelectMode {
                Button(role: .destructive) {
                    onDelete(pdf)
                } label: {
                    Label(AppStrings.Actions.delete, systemImage: AppImages.trash)
                }
                
                Button {
                    onMove(pdf)
                } label: {
                    Label(AppStrings.Actions.move, systemImage: AppImages.folderAdd)
                }
                .tint(AppColors.primary)
            }
        }
    }
}
