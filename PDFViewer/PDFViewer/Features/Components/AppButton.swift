//
//  AppButton.swift
//  PDFViewer
//
//  The main button and the quiet one under it, with press animation and haptics.
//

import SwiftUI

struct AppPrimaryButton: View {
    let title: String
    var icon: String? = nil
    var isFullWidth: Bool = true
    let action: () -> Void
    
    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            HStack(spacing: AppSpacing.xs) {
                if let icon {
                    Image(systemName: icon)
                        .foregroundColor(AppColors.onPrimary)
                }
                Text(title)
                    .primaryButtonLabelStyle()
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, AppSpacing.xs)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .frame(minHeight: AppSpacing.barHeight)
            .background(AppColors.accent, in: Capsule())
        }
        .buttonStyle(AppPressableStyle())
    }
}

/// A quiet action under a main button.
struct AppTextButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFonts.documentTitle)
                .foregroundColor(AppColors.accentText)
                .multilineTextAlignment(.center)
                .frame(minHeight: AppSpacing.iconButtonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableStyle())
    }
}

#Preview {
    VStack(spacing: AppSpacing.md) {
        AppPrimaryButton(title: "Primary Action", icon: "arrow.right") {}
    }
    .padding()
}
