//
//  EmptyStateView.swift
//  PDFViewer
//
//  Created by Habibur Rahman
//

import SwiftUI

struct EmptyStateView: View {
    let onImport: () -> Void
    
    var body: some View {
        AppEmptyState(
            icon: AppImages.document,
            title: AppStrings.EmptyState.title,
            subtitle: AppStrings.EmptyState.subtitle,
            actionTitle: AppStrings.EmptyState.importButton,
            action: onImport
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
    }
}

#Preview {
    EmptyStateView(onImport: {})
}
