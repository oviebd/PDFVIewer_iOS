//
//  LibraryDetailPlaceholder.swift
//  PDFViewer
//
//  Empty detail pane for iPad split view when no PDF is selected.
//

import SwiftUI

struct LibraryDetailPlaceholder: View {
    var body: some View {
        AppEmptyState(
            icon: AppImages.book,
            title: AppStrings.PDFList.selectDocumentTitle,
            subtitle: AppStrings.PDFList.selectDocumentSubtitle
        )
        .readableContentWidth()
        .appScreenBackground()
    }
}

#Preview {
    LibraryDetailPlaceholder()
}
