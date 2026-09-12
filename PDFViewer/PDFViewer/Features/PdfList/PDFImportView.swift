//
//  PDFImportView.swift
//  PDFViewer
//
//  Created by Antigravity on 8/2/26.
//

import SwiftUI

struct PDFImportView: View {
    @StateObject var viewModel: PDFImportViewModel
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusHeader
                
                Divider()
                
                List(viewModel.importItems) { item in
                    HStack(spacing: AppSpacing.sm) {
                        ZStack {
                            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                                .fill(AppColors.brandSurface)
                                .frame(width: AppSpacing.colorIndicatorMedium, height: AppSpacing.colorIndicatorMedium)
                            
                            Image(systemName: AppImages.document)
                                .foregroundColor(AppColors.primary.opacity(0.85))
                        }
                        
                        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                            Text(item.fileName)
                                .font(AppFonts.body.weight(.medium))
                                .lineLimit(1)
                            
                            statusLabel(for: item)
                        }
                        
                        Spacer()
                        
                        if item.status == .importing {
                            ProgressView()
                        } else {
                            Image(systemName: item.status.iconName)
                                .foregroundColor(item.status.iconColor)
                                .font(AppFonts.title2)
                        }
                    }
                    .padding(.vertical, AppSpacing.xxs)
                    .listRowSeparator(.visible)
                }
                .listStyle(.plain)
            }
            .appScreenBackground()
            .navigationTitle(AppStrings.Import.title)
            .navigationBarTitleDisplayMode(.inline)
            .solidNavigationChrome()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if viewModel.isImporting {
                        Button(AppStrings.Navigation.cancel) {
                            viewModel.cancelImport()
                        }
                        .foregroundColor(AppColors.error)
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if viewModel.isCompleted || viewModel.isCancelled {
                        Button(AppStrings.Navigation.done) {
                            dismiss()
                        }
                        .fontWeight(.bold)
                    }
                }
            }
            .onAppear {
                viewModel.startImport()
            }
        }
    }
    
    @ViewBuilder
    private var statusHeader: some View {
        if viewModel.isImporting {
            importingHeader
        } else if viewModel.isCompleted {
            completedHeader(icon: AppImages.checkCircle, color: AppColors.success,
                            title: AppStrings.Import.complete,
                            subtitle: AppStrings.Import.completeSummary(viewModel.successCount, viewModel.totalCount))
        } else if viewModel.isCancelled {
            completedHeader(icon: "xmark.circle.fill", color: AppColors.warning,
                            title: AppStrings.Import.cancelled,
                            subtitle: AppStrings.Import.cancelledSummary(viewModel.successCount))
        }
    }
    
    private var importingHeader: some View {
        VStack(spacing: AppSpacing.md) {
            ZStack {
                Circle()
                    .stroke(AppColors.primary.opacity(0.15), lineWidth: AppSpacing.xs)
                    .frame(width: 80, height: 80)
                
                ProgressView()
                    .scaleEffect(1.5)
            }
            
            VStack(spacing: AppSpacing.xxs) {
                Text(viewModel.currentlyImportingItem?.fileName ?? AppStrings.Import.importing)
                    .font(AppFonts.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.md)
                
                Text(AppStrings.Import.progressCompleted(viewModel.successCount, viewModel.totalCount))
                    .subheadlineStyle()
            }
        }
        .padding(.vertical, AppSpacing.xxl)
        .frame(maxWidth: .infinity)
        .background(AppColors.surfaceLight)
    }
    
    private func completedHeader(icon: String, color: Color, title: String, subtitle: String) -> some View {
        VStack(spacing: AppSpacing.sm) {
            Image(systemName: icon)
                .font(AppFonts.stateIconLarge)
                .foregroundColor(color)
                .appShadowLight()
            
            VStack(spacing: AppSpacing.xxs) {
                Text(title)
                    .font(AppFonts.title2.bold())
                    .foregroundColor(AppColors.textPrimary)
                
                Text(subtitle)
                    .subheadlineStyle()
            }
        }
        .padding(.vertical, AppSpacing.xxl)
        .frame(maxWidth: .infinity)
        .background(AppColors.surfaceLight)
        .transition(AppAnimations.fadeScale)
    }
    
    @ViewBuilder
    private func statusLabel(for item: ImportItem) -> some View {
        if case let .failed(error) = item.status {
            Text(error)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.error)
        } else if item.status == .duplicate {
            Text(AppStrings.Import.alreadyInLibrary)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.warning)
        } else if item.status == .pending {
            Text(AppStrings.Import.waiting)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.textSecondary)
        } else if item.status == .success {
            Text(AppStrings.Import.success)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.success)
        }
    }
}
