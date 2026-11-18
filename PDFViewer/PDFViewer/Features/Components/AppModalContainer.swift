//
//  AppModalContainer.swift
//  PDFViewer
//
//  Scrim + centered card container for dialogs and alerts.
//

import SwiftUI

struct AppModalContainer<Content: View>: View {
    @Binding var isPresented: Bool
    var dismissOnBackgroundTap: Bool = true
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        ZStack {
            AppColors.scrim
                .ignoresSafeArea()
                .onTapGesture {
                    if dismissOnBackgroundTap {
                        withAnimation(AppAnimations.modalSpring) {
                            isPresented = false
                        }
                    }
                }
            
            content()
                .padding(.horizontal, AppSpacing.xxxl)
                .transition(AppAnimations.fadeScale)
        }
    }
}

struct AppModalCard<Content: View>: View {
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        content()
            .padding(AppSpacing.xl)
            .background(AppColors.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                    .stroke(AppColors.separator.opacity(0.3), lineWidth: AppSpacing.borderThin)
            )
            .appShadowHeavy()
            .adaptiveModalWidth()
    }
}

#Preview {
    AppModalContainer(isPresented: .constant(true)) {
        AppModalCard {
            VStack(spacing: AppSpacing.md) {
                Text(AppStrings.Viewer.goToPage)
                    .font(AppFonts.modalTitle)
                    .foregroundColor(AppColors.textPrimary)
                Text("Modal content goes here")
                    .subheadlineStyle()
            }
        }
    }
}
