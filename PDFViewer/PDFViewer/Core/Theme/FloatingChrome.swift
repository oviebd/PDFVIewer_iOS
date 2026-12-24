//
//  FloatingChrome.swift
//  PDFViewer
//
//  The one place that decides how floating controls look.
//

import SwiftUI

extension View {
    /// Background for a control that floats over content: Liquid Glass on iOS 26 and later,
    /// a blurred material before that.
    @ViewBuilder
    func floatingChrome<S: Shape>(in shape: S = Capsule()) -> some View {
        if #available(iOS 26.0, *) {
            // The tint keeps icons readable in dark mode, where the page underneath is still white.
            glassEffect(.regular.tint(AppColors.surface.opacity(0.75)).interactive(), in: shape)
                // Glass alone disappears on a white page.
                .shadow(color: .black.opacity(0.1), radius: 10, y: 3)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(AppColors.separator.opacity(0.4), lineWidth: AppSpacing.borderThin))
                .appShadowMedium()
        }
    }
}

#Preview {
    HStack(spacing: AppSpacing.sm) {
        ControlButton(systemName: AppImages.zoomOut, accessibilityLabel: AppStrings.Viewer.zoomOut) {}
        Text("412 of 1,078").font(AppFonts.pageProgress).padding().floatingChrome()
    }
    .padding(AppSpacing.xxxl)
    .background(AppColors.ground)
}
