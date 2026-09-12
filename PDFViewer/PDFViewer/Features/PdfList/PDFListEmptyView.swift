//
//  PDFListEmptyView.swift
//  PDFViewer
//
//  Created by Antigravity
//

import SwiftUI

struct PDFListEmptyView: View {
    var onImport: () -> Void

    var body: some View {
        EmptyStateView(onImport: onImport)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.background)
    }
}
