//
//  AppToast.swift
//  PDFViewer
//
//  Standardized toast overlay with spring animation.
//

import SwiftUI

struct AppToast: View {
    let message: String
    
    var body: some View {
        Text(message)
            .font(AppFonts.subheadline)
            .foregroundColor(AppColors.onPrimary)
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, AppSpacing.sm)
            .background(AppColors.toastBackground)
            .clipShape(Capsule())
            .appShadowMedium()
    }
}

struct AppToastOverlay: ViewModifier {
    let message: String?
    var bottomPadding: CGFloat = AppSpacing.xxxl
    
    func body(content: Content) -> some View {
        ZStack(alignment: .bottom) {
            content
            
            if let message {
                AppToast(message: message)
                    .padding(.bottom, bottomPadding)
                    .transition(AppAnimations.slideUp)
            }
        }
        .animation(AppAnimations.smoothSpring, value: message)
    }
}

extension View {
    func appToast(message: String?, bottomPadding: CGFloat = AppSpacing.xxxl) -> some View {
        modifier(AppToastOverlay(message: message, bottomPadding: bottomPadding))
    }
}

#Preview {
    ZStack {
        AppColors.background.ignoresSafeArea()
    }
    .appToast(message: "Backed up 'Document.pdf'")
}
