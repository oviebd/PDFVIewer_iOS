//
//  AppIconBadge.swift
//  PDFViewer
//
//  Tinted icon badge used in settings rows, AI tiles, and cloud.
//

import SwiftUI

struct AppIconBadge: View {
    let systemName: String
    var size: CGFloat = AppSpacing.colorIndicatorMedium
    var iconFont: Font = AppFonts.iconSmall
    var tint: Color = AppColors.primary
    var background: Color = AppColors.iconBadgeBackground
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                .fill(background)
                .frame(width: size, height: size)
            
            Image(systemName: systemName)
                .font(iconFont)
                .foregroundColor(tint)
        }
    }
}

#Preview {
    HStack(spacing: AppSpacing.md) {
        AppIconBadge(systemName: AppImages.cloud)
        AppIconBadge(systemName: AppImages.settings, tint: AppColors.brandSecondary)
    }
    .padding()
}
