//
//  AppSettingsSection.swift
//  PDFViewer
//
//  Grouped settings section with header and card container.
//

import SwiftUI

struct AppSettingsSection<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var edgeToEdge: Bool = false
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                AppSectionHeader(title: title)
                
                if let subtitle {
                    Text(subtitle)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                        .padding(.horizontal, AppSpacing.xxs)
                }
            }
            
            content()
                .padding(edgeToEdge ? 0 : AppSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCardStyle()
        }
    }
}

#Preview {
    AppSettingsSection(
        title: AppStrings.Settings.appearance,
        subtitle: AppStrings.Settings.themeSectionHint
    ) {
        Text("Section content")
            .subheadlineStyle()
    }
    .padding()
    .background(AppColors.background)
}
