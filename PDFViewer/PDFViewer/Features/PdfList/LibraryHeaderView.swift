//
//  LibraryHeaderView.swift
//  PDFViewer
//
//  Custom home header: title row, inline search, and filter pills.
//

import SwiftUI

struct LibraryHeaderView: View {
    @ObservedObject var viewModel: PDFListViewModel
    @Binding var layoutMode: LibraryLayoutMode
    var documentCount: Int
    var isMultiSelectMode: Bool
    var onSettings: () -> Void
    var onImport: () -> Void
    var onCreateFolder: () -> Void
    var onCancelMultiSelect: () -> Void
    var onToggleSelectAll: () -> Void
    var isAllSelected: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            titleRow
            if !isMultiSelectMode {
                searchField
            }
            FilterSegmentView(
                folders: viewModel.folders,
                currentSelection: viewModel.currentSelection,
                onCreate: onCreateFolder,
                onSelect: { viewModel.updateSelection($0) },
                onDelete: { viewModel.deleteFolder($0) },
                viewModel: viewModel
            )
            Divider()
        }
        .background(AppColors.background)
    }
    
    private var titleRow: some View {
        HStack(spacing: AppSpacing.sm) {
            if isMultiSelectMode {
                Button(AppStrings.Navigation.cancel, action: onCancelMultiSelect)
                    .font(AppFonts.body.weight(.medium))
                    .foregroundColor(AppColors.primary)
                
                Spacer()
                
                Text(AppStrings.PDFList.documentCount(viewModel.selectedPDFKeys.count))
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.textSecondary)
                
                Spacer()
                
                Button(isAllSelected ? AppStrings.PDFList.deselectAll : AppStrings.PDFList.selectAll,
                       action: onToggleSelectAll)
                    .font(AppFonts.body.weight(.medium))
                    .foregroundColor(AppColors.primary)
            } else {
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(AppStrings.Navigation.library)
                        .font(AppFonts.title2.weight(.bold))
                        .foregroundColor(AppColors.textPrimary)
                    
                    Text(AppStrings.PDFList.documentCount(documentCount))
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textSecondary)
                }
                
                Spacer()
                
                HStack(spacing: AppSpacing.xs) {
                    SolidIconButton(
                        systemName: layoutMode.toggleIcon,
                        size: AppSpacing.iconButtonSize,
                        backgroundColor: AppColors.brandSurface,
                        action: {
                            AppHaptics.selection()
                            withAnimation(AppAnimations.smoothSpring) {
                                layoutMode.toggle()
                            }
                        }
                    )
                    .accessibilityLabel(layoutMode.accessibilityLabel)
                    
                    SolidIconButton(
                        systemName: AppImages.download,
                        size: AppSpacing.iconButtonSize,
                        backgroundColor: AppColors.brandSurface,
                        foregroundColor: AppColors.primary,
                        action: onImport
                    )
                    
                    SolidIconButton(
                        systemName: AppImages.settings,
                        size: AppSpacing.iconButtonSize,
                        backgroundColor: AppColors.brandSurface,
                        action: onSettings
                    )
                }
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.top, AppSpacing.sm)
        .padding(.bottom, AppSpacing.xs)
    }
    
    private var searchField: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: AppImages.search)
                .font(AppFonts.iconSmall)
                .foregroundColor(AppColors.textTertiary)
            
            TextField(AppStrings.PDFList.searchPrompt, text: $viewModel.searchText)
                .font(AppFonts.body)
                .foregroundColor(AppColors.textPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: AppImages.close)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityLabel(AppStrings.PDFList.clearSearch)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
        .background(AppColors.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
        .padding(.horizontal, AppSpacing.md)
        .padding(.bottom, AppSpacing.sm)
    }
}
