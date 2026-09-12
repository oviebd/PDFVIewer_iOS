//
//  SettingsLinkRow.swift
//  PDFViewer
//
//  Tappable settings row for navigation links and actions.
//

import SwiftUI

struct SettingsLinkRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var tint: Color = AppColors.primary
    var showsChevron: Bool = true
    
    var body: some View {
        HStack(spacing: AppSpacing.md) {
            AppIconBadge(systemName: icon, tint: tint)
            
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(title)
                    .font(AppFonts.body.weight(.medium))
                    .foregroundColor(AppColors.textPrimary)
                
                if let subtitle {
                    Text(subtitle)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textSecondary)
                        .lineLimit(2)
                }
            }
            
            Spacer(minLength: AppSpacing.xs)
            
            if showsChevron {
                Image(systemName: AppImages.chevronRight)
                    .font(AppFonts.caption.weight(.semibold))
                    .foregroundColor(AppColors.textTertiary)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
        .contentShape(Rectangle())
    }
}

#Preview {
    VStack(spacing: 0) {
        SettingsLinkRow(
            icon: AppImages.cloud,
            title: AppStrings.Cloud.backupTitle,
            subtitle: AppStrings.Settings.backupSubtitle
        )
        Divider().padding(.leading, 68)
        SettingsLinkRow(
            icon: AppImages.restore,
            title: AppStrings.Settings.restorePurchases
        )
    }
    .appCardStyle()
    .padding()
    .background(AppColors.background)
}
