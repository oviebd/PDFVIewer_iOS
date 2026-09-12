//
//  SaveSuccessModalView.swift
//  PDFViewer
//
//  Created by Habibur_Periscope on 12/2/26.
//

import SwiftUI

struct SaveSuccessModalView: View {
    let fileName: String
    let fileLocation: String
    let onOpenLocation: () -> Void
    let onShare: () -> Void
    let onClose: () -> Void
    
    var body: some View {
        AppModalCard {
            VStack(spacing: AppSpacing.lg) {
                ZStack {
                    Circle()
                        .fill(AppColors.success.opacity(0.12))
                        .frame(width: 80, height: 80)
                    
                    Image(systemName: AppImages.checkCircle)
                        .font(AppFonts.stateIconMedium)
                        .foregroundColor(AppColors.success)
                }
                .padding(.top, AppSpacing.sm)
                
                VStack(spacing: AppSpacing.xs) {
                    Text(AppStrings.Viewer.success)
                        .font(AppFonts.modalTitle)
                        .foregroundColor(AppColors.textPrimary)
                    
                    Text(AppStrings.Viewer.saveSuccessMessage(fileName, fileLocation))
                        .subheadlineStyle()
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppSpacing.sm)
                }
                
                VStack(spacing: AppSpacing.md) {
                    AppPrimaryButton(title: AppStrings.Viewer.openLocation, icon: "folder.fill") {
                        onOpenLocation()
                    }
                    
                    HStack(spacing: AppSpacing.md) {
                        AppAccentOutlineButton(title: AppStrings.Viewer.share, icon: AppImages.download) {
                            onShare()
                        }
                        
                        AppSecondaryButton(title: AppStrings.Navigation.close, isFullWidth: true) {
                            onClose()
                        }
                    }
                }
            }
        }
        .transition(AppAnimations.fadeScale)
    }
}

#Preview {
    ZStack {
        AppColors.scrim.ignoresSafeArea()
        SaveSuccessModalView(
            fileName: "Document_annotated.pdf",
            fileLocation: "/Documents/PDFs",
            onOpenLocation: {},
            onShare: {},
            onClose: {}
        )
        .padding(AppSpacing.lg)
    }
}
