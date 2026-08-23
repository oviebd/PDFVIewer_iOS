//
//  SelectablePDFView.swift
//  PDFViewer
//

import PDFKit
import UIKit

final class SelectablePDFView: PDFView {
    var onExplainRequested: ((String, Int) -> Void)?
    var isDrawingEnabled: Bool = false

    override func buildMenu(with builder: UIMenuBuilder) {
        super.buildMenu(with: builder)
        guard !isDrawingEnabled,
              let selection = currentSelection,
              let selectedText = selection.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !selectedText.isEmpty,
              let page = selection.pages.first,
              let document = document else {
            return
        }

        let pageNumber = document.index(for: page) + 1
        let action = UIAction(title: AppStrings.AI.explainWithAI) { [weak self] _ in
            self?.onExplainRequested?(selectedText, pageNumber)
        }
        builder.insertChild(UIMenu(title: "", options: .displayInline, children: [action]), atStartOfMenu: .standardEdit)
    }
}
