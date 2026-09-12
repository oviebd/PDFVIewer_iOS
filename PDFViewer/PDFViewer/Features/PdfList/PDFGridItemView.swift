//
//  PDFGridItemView.swift
//  PDFViewer
//
//  Grid card for library PDF items.
//

import SwiftUI

struct PDFGridItemView: View {
    let pdf: PDFModelData
    let isMultiSelectMode: Bool
    let isSelected: Bool
    var isUploadedToCloud: Bool = false
    let toggleFavorite: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            thumbnail
            
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(pdf.title ?? AppStrings.PDFInfo.untitledDocument)
                    .font(AppFonts.headline)
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                
                Text(AppStrings.PDFInfo.pageCount(pdf.totalPageCount))
                    .font(AppFonts.caption)
                    .foregroundColor(AppColors.textSecondary)
                
                if let lastOpened = pdf.lastOpenTime {
                    Text("\(AppStrings.PDFInfo.opened) \(lastOpened.timeAgoDisplay())")
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                        .lineLimit(1)
                }
            }
        }
        .animation(AppAnimations.smoothSpring, value: isMultiSelectMode)
        .animation(AppAnimations.smoothSpring, value: isSelected)
    }
    
    private var thumbnail: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let image = pdf.thumbImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        LinearGradient(
                            colors: AppColors.thumbnailGradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: AppImages.document)
                            .font(AppFonts.iconLarge)
                            .foregroundColor(AppColors.placeholder)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous)
                    .stroke(AppColors.separator.opacity(0.3), lineWidth: AppSpacing.borderThin)
            )
            .appShadowMedium()
            
            if isMultiSelectMode {
                Image(systemName: isSelected ? AppImages.checkCircle : AppImages.circle)
                    .font(AppFonts.selectionIcon)
                    .foregroundColor(isSelected ? AppColors.primary : AppColors.inactive)
                    .padding(AppSpacing.xs)
                    .background(AppColors.surface.opacity(0.9), in: Circle())
                    .padding(AppSpacing.xs)
            } else {
                HStack(spacing: AppSpacing.xxs) {
                    if isUploadedToCloud {
                        Image(systemName: AppImages.cloudDone)
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.success)
                            .padding(AppSpacing.xxs)
                            .background(AppColors.surface, in: Circle())
                    }
                    
                    Button(action: {
                        AppHaptics.light()
                        toggleFavorite()
                    }) {
                        Image(systemName: pdf.isFavorite ? AppImages.heartFill : AppImages.heart)
                            .font(AppFonts.caption)
                            .foregroundColor(pdf.isFavorite ? AppColors.favorite : AppColors.inactive)
                            .padding(AppSpacing.xxs)
                            .background(AppColors.surface.opacity(0.9), in: Circle())
                    }
                    .buttonStyle(AppPressableStyle())
                }
                .padding(AppSpacing.xxs)
            }
            
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Text("\(pdf.totalPageCount)")
                        .font(AppFonts.badge)
                        .foregroundColor(AppColors.onPrimary)
                        .padding(.horizontal, AppSpacing.xs)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(AppColors.primary.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(AppSpacing.xs)
                }
            }
        }
    }
}

#Preview {
    PDFGridItemView(
        pdf: samplePDFModelData,
        isMultiSelectMode: false,
        isSelected: false,
        toggleFavorite: {}
    )
    .padding()
    .frame(width: 180)
}
