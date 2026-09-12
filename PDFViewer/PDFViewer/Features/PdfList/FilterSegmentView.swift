//
//  FilterSegmentView.swift
//  PDFViewer
//
//  Created by Habibur Rahman
//

import SwiftUI

struct FilterSegmentView: View {
    let folders: [FolderModelData]
    let currentSelection: PDFListSelection
    let onCreate: () -> Void
    let onSelect: (PDFListSelection) -> Void
    let onDelete: (FolderModelData) -> Void
    @ObservedObject var viewModel: PDFListViewModel
    
    @Namespace private var pillNamespace
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.sm) {
                AppFilterPill(
                    title: AppStrings.Filters.all,
                    count: viewModel.allPdfModels.count,
                    color: AppColors.filterAll,
                    isSelected: currentSelection == .all,
                    namespace: pillNamespace,
                    action: { onSelect(.all) }
                )
                
                AppFilterPill(
                    title: AppStrings.Filters.favorites,
                    count: viewModel.allPdfModels.filter { $0.isFavorite }.count,
                    color: AppColors.filterFavorite,
                    isSelected: currentSelection == .favorite,
                    namespace: pillNamespace,
                    action: { onSelect(.favorite) }
                )
                
                AppFilterPill(
                    title: AppStrings.Filters.recent,
                    count: viewModel.allPdfModels.count,
                    color: AppColors.filterRecent,
                    isSelected: currentSelection == .recent,
                    namespace: pillNamespace,
                    action: { onSelect(.recent) }
                )
                
                ForEach(Array(folders.enumerated()), id: \.element.id) { index, folder in
                    AppFilterPill(
                        title: folder.title,
                        count: viewModel.allPdfModels.filter { folder.pdfIds.contains($0.key) }.count,
                        color: AppColors.folderColor(for: index),
                        isSelected: currentSelection == .folder(folder),
                        namespace: pillNamespace,
                        action: { onSelect(.folder(folder)) }
                    )
                    .contextMenu {
                        Button(role: .destructive) {
                            onDelete(folder)
                        } label: {
                            Label(AppStrings.Actions.delete, systemImage: AppImages.trash)
                        }
                    }
                }
                
                Button(action: onCreate) {
                    HStack(spacing: AppSpacing.xxs) {
                        Image(systemName: AppImages.addCircle)
                            .font(AppFonts.iconSmall)
                        Text(AppStrings.Filters.new)
                            .font(AppFonts.iconSmall)
                    }
                    .foregroundColor(AppColors.inactive)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xs)
                    .background(
                        Capsule()
                            .stroke(AppColors.separator, lineWidth: AppSpacing.borderNormal)
                    )
                }
                .buttonStyle(AppPressableStyle())
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
        }
        .background(AppColors.background)
    }
}

#Preview {
    FilterSegmentView(
        folders: [],
        currentSelection: .all,
        onCreate: {},
        onSelect: { _ in },
        onDelete: { _ in },
        viewModel: PDFListViewModel(repository: PDFLocalRepositoryImpl(store: try! PDFLocalDataStore()))
    )
}
