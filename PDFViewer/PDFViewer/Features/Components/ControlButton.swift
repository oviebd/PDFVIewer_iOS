//
//  ControlButton.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 28/5/25.
//

import SwiftUI

struct ControlButton: View {
    var systemName: String
    var color: Color = AppColors.surfaceLight
    var foreground: Color = AppColors.textPrimary
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(AppFonts.controlButton)
                .foregroundColor(foreground)
                .frame(width: 44, height: 44)
                .background(
                    Circle()
                        .fill(color)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: AppSpacing.lg) {
        ControlButton(systemName: "plus") {
        }
        ControlButton(systemName: "minus", color: AppColors.primary, foreground: AppColors.onPrimary) {
            print("Minus tapped")
        }
        ControlButton(systemName: AppImages.download, color: AppColors.success, foreground: AppColors.onPrimary) {
        }
    }
    .padding()
    .background(AppColors.surfaceSecondary)
}
