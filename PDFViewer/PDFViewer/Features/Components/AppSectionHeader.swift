//
//  AppSectionHeader.swift
//  PDFViewer
//
//  Standardized section header for grouped screens.
//

import SwiftUI

struct AppSectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title)
            .sectionHeaderStyle()
            .padding(.horizontal, AppSpacing.xxs)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: AppSpacing.sm) {
        AppSectionHeader(title: AppStrings.Settings.appearance)
        AppCard {
            Text("Section content")
                .padding(AppSpacing.md)
        }
    }
    .padding()
    .background(AppColors.background)
}
