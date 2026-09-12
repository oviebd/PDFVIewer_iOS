//
//  AppShadows.swift
//  PDFViewer
//
//  Centralized shadow and card surface modifiers.
//

import SwiftUI

extension View {
    /// Light elevation shadow for subtle depth
    func appShadowLight() -> some View {
        shadow(color: AppColors.shadowLight, radius: AppSpacing.shadowRadiusLight, x: 0, y: 2)
    }
    
    /// Medium elevation shadow for cards and FABs
    func appShadowMedium() -> some View {
        shadow(color: AppColors.shadowMedium, radius: AppSpacing.shadowRadiusMedium, x: 0, y: 4)
    }
    
    /// Heavy elevation shadow for modals and floating elements
    func appShadowHeavy() -> some View {
        shadow(color: AppColors.shadowHeavy, radius: AppSpacing.shadowRadiusHeavy, x: 0, y: 8)
    }
    
    /// Standard card surface: background, continuous corners, light border, shadow
    func appCardStyle(cornerRadius: CGFloat = AppSpacing.cornerRadiusXL) -> some View {
        self
            .background(AppColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppColors.separator.opacity(0.35), lineWidth: AppSpacing.borderThin)
            )
            .appShadowLight()
    }
    
    /// Elevated card with stronger shadow
    func appElevatedCardStyle(cornerRadius: CGFloat = AppSpacing.cornerRadiusXL) -> some View {
        self
            .background(AppColors.elevatedSurface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppColors.separator.opacity(0.25), lineWidth: AppSpacing.borderThin)
            )
            .appShadowMedium()
    }
}
