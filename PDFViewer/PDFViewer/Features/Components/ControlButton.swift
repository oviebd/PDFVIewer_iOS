//
//  ControlButton.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 28/5/25.
//

import SwiftUI

struct ControlButton: View {
    var systemName: String
    var color: Color = AppColors.elevatedSurface
    var foreground: Color = AppColors.textPrimary
    var action: () -> Void

    var body: some View {
        SolidCircleButton(size: AppSpacing.iconButtonSize, backgroundColor: color, action: action) {
            Image(systemName: systemName)
                .font(AppFonts.controlButton)
                .foregroundColor(foreground)
        }
        .appShadowMedium()
    }
}

#Preview {
    VStack(spacing: AppSpacing.lg) {
        ControlButton(systemName: "plus") {}
        ControlButton(systemName: "minus", color: AppColors.primary, foreground: AppColors.onPrimary) {}
    }
    .padding()
    .background(AppColors.surfaceSecondary)
}
