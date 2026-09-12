//
//  AppEmptyState.swift
//  PDFViewer
//
//  Unified empty and loading state views.
//

import SwiftUI

struct AppEmptyState: View {
    let icon: String
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    
    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            ZStack {
                Circle()
                    .fill(AppColors.brandSurface)
                    .frame(width: 100, height: 100)
                
                Image(systemName: icon)
                    .font(AppFonts.iconXLarge)
                    .foregroundStyle(
                        LinearGradient(
                            colors: AppColors.primaryGradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            
            VStack(spacing: AppSpacing.xs) {
                Text(title)
                    .emptyStateTitleStyle()
                    .multilineTextAlignment(.center)
                
                Text(subtitle)
                    .subheadlineStyle()
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.xl)
            }
            
            if let actionTitle, let action {
                AppPrimaryButton(title: actionTitle, icon: AppImages.addCircle) {
                    action()
                }
                .padding(.horizontal, AppSpacing.xxxl)
                .padding(.top, AppSpacing.sm)
            }
        }
        .padding(AppSpacing.xl)
    }
}

struct AppLoadingState: View {
    var message: String = AppStrings.Common.loading
    
    var body: some View {
        VStack(spacing: AppSpacing.md) {
            ProgressView()
                .scaleEffect(1.2)
            Text(message)
                .subheadlineStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Empty") {
    AppEmptyState(
        icon: AppImages.document,
        title: AppStrings.EmptyState.title,
        subtitle: AppStrings.EmptyState.subtitle,
        actionTitle: AppStrings.EmptyState.importButton
    ) {}
    .background(AppColors.background)
}

#Preview("Loading") {
    AppLoadingState(message: AppStrings.Cloud.loading)
        .background(AppColors.background)
}
