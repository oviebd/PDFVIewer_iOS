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
}
