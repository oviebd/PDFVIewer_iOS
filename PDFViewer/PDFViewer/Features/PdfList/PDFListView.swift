//
//  PDFListView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 4/4/25.
//

import SwiftUI

/// Backward-compatible entry point; delegates to adaptive root layout.
struct PDFListView: View {
    var body: some View {
        AppRootView()
    }
}

#Preview {
    PDFListView()
        .environmentObject(AppTheme.shared)
        .environmentObject(DrawingToolManager.dummyData())
}
