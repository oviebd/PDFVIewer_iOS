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
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture {
                    onCancel()
                }
            
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(AppColors.iconBadgeBackground)
                        .frame(width: 70, height: 70)

                    Image(systemName: "sparkles")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundColor(AppColors.primary)
                }
                .padding(.top, 8)
                
                Text(title)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(AppColors.textPrimary)
                
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(AppColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                
                HStack(spacing: 12) {
                    Button(action: onCancel) {
                        Text(AppStrings.Navigation.cancel)
                            .font(.headline)
                            .foregroundColor(AppColors.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(AppColors.secondaryButtonBackground)
                            .cornerRadius(14)
                    }
                    
                    Button(action: onUpgrade) {
                        Text("Upgrade")
                            .font(.headline)
                            .foregroundColor(AppColors.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: AppColors.premiumGradient),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(14)
                            .shadow(color: AppColors.primary.opacity(0.3), radius: 6, x: 0, y: 3)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .frame(maxWidth: 320)
            .background(AppColors.cardBackground)
            .cornerRadius(24)
            .padding(.horizontal, 40)
        }
    }
}

// MARK: - View Extension for Easy Use

extension View {
    func premiumFeatureAlert(
        isPresented: Binding<Bool>,
        title: String = "Premium Feature",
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
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .zIndex(100)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isPresented.wrappedValue)
    }
}

#Preview {
    ZStack {
        AppColors.background.ignoresSafeArea()
        
        PremiumFeatureAlert(
            title: "Premium Feature",
            message: "Free users can create only one profile.\nUpgrade to Premium to add more profiles.",
            onUpgrade: { print("Upgrade tapped") },
            onCancel: { print("Cancel tapped") }
        )
    }
}
