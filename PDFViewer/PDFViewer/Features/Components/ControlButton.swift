//
//  ControlButton.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 28/5/25.
//

import SwiftUI

/// Round icon button that floats over a document.
struct ControlButton: View {
    let systemName: String
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            Image(systemName: systemName)
                .font(AppFonts.iconMedium)
                .foregroundColor(AppColors.ink)
                .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                .contentShape(Circle())
                .floatingChrome(in: Circle())
        }
        .buttonStyle(AppPressableStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

#Preview {
    VStack(spacing: AppSpacing.lg) {
        ControlButton(systemName: AppImages.zoomIn, accessibilityLabel: AppStrings.Viewer.zoomIn) {}
        ControlButton(systemName: AppImages.zoomOut, accessibilityLabel: AppStrings.Viewer.zoomOut) {}
    }
    .padding()
    .background(AppColors.ground)
}
