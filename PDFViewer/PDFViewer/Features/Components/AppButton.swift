//
//  AppButton.swift
//  PDFViewer
//
//  Primary and secondary action buttons with press animation and haptics.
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
            }
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .frame(height: AppSpacing.buttonHeight)
            .background(
                LinearGradient(
                    colors: AppColors.primaryGradient,
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
            .appShadowLight()
        }
        .buttonStyle(AppPressableStyle())
    }
}

struct AppSecondaryButton: View {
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
                }
                Text(title)
                    .font(AppFonts.buttonLabel)
                    .foregroundColor(AppColors.textPrimary)
            }
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .frame(height: AppSpacing.buttonHeight)
            .background(AppColors.secondaryButtonBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
        }
        .buttonStyle(AppPressableStyle())
    }
}

struct AppAccentOutlineButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    
    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            HStack(spacing: AppSpacing.xs) {
                if let icon {
                    Image(systemName: icon)
                }
                Text(title)
                    .font(AppFonts.buttonLabel)
                    .foregroundColor(AppColors.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: AppSpacing.modalButtonHeight)
            .background(AppColors.brandSurface)
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
        }
        .buttonStyle(AppPressableStyle())
    }
}

#Preview {
    VStack(spacing: AppSpacing.md) {
        AppPrimaryButton(title: "Primary Action", icon: "arrow.right") {}
        AppSecondaryButton(title: "Secondary Action") {}
        AppAccentOutlineButton(title: "Outline Action", icon: "square.and.arrow.up") {}
    }
    .padding()
}
