//
//  PremiumFeatureAlert.swift
//  PDFViewer
//
//  Created by Habibur_Periscope on 13/2/26.
//

import SwiftUI

struct PremiumFeatureAlert: View {
    let title: String
    let message: String
    let onUpgrade: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        ZStack {
            AppColors.tapCatcher
                .ignoresSafeArea()
                .onTapGesture { onCancel() }
            
            AppModalCard {
                VStack(spacing: AppSpacing.lg) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: AppColors.premiumGradient.map { $0.opacity(0.2) },
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 70, height: 70)

                        Image(systemName: AppImages.ai)
                            .font(AppFonts.iconLarge)
                            .foregroundStyle(
                                LinearGradient(colors: AppColors.premiumGradient, startPoint: .leading, endPoint: .trailing)
                            )
                    }
                    
                    VStack(spacing: AppSpacing.xs) {
                        Text(title)
                            .font(AppFonts.modalTitle)
                            .foregroundColor(AppColors.textPrimary)
                        
                        Text(message)
                            .subheadlineStyle()
                            .multilineTextAlignment(.center)
                    }
                    
                    HStack(spacing: AppSpacing.sm) {
                        AppSecondaryButton(title: AppStrings.Navigation.cancel, action: onCancel)
                        AppPrimaryButton(title: AppStrings.Premium.upgrade, action: onUpgrade)
                    }
                }
            }
            .adaptiveModalWidth()
            .padding(.horizontal, AppSpacing.xxxl)
        }
    }
}

extension View {
    func premiumFeatureAlert(
        isPresented: Binding<Bool>,
        title: String = AppStrings.Premium.featureTitle,
        message: String,
        onUpgrade: @escaping () -> Void
    ) -> some View {
        ZStack {
            self
            
            if isPresented.wrappedValue {
                PremiumFeatureAlert(
                    title: title,
                    message: message,
                    onUpgrade: {
                        isPresented.wrappedValue = false
                        onUpgrade()
                    },
                    onCancel: {
                        isPresented.wrappedValue = false
                    }
                )
                .transition(AppAnimations.fadeScale)
                .zIndex(100)
            }
        }
        .animation(AppAnimations.modalSpring, value: isPresented.wrappedValue)
    }
}

#Preview {
    ZStack {
        AppColors.background.ignoresSafeArea()
        
        PremiumFeatureAlert(
            title: AppStrings.Premium.featureTitle,
            message: "Upgrade to unlock this feature.",
            onUpgrade: {},
            onCancel: {}
        )
    }
}
