//
//  SingleAnnotationItemView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 13/5/25.
//

import SwiftUI

struct SingleAnnotationItemView: View {
    @EnvironmentObject var drawingToolManager: DrawingToolManager

    var itemAnnotationSetting: PDFAnnotationSetting

    var onDrawingToolSelected: ((PDFAnnotationSetting) -> Void)?
    var onPalettePressed: ((PDFAnnotationSetting) -> Void)?

    private var isSelected: Bool {
        drawingToolManager.selectePdfdSetting == itemAnnotationSetting
    }

    var body: some View {
        Button {
            onDrawingToolSelected?(itemAnnotationSetting)
        } label: {
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppColors.toolSelected)
                        .frame(
                            width: AnnotationToolbarLayout.buttonSize,
                            height: AnnotationToolbarLayout.buttonSize
                        )
                }

                Image(systemName: itemAnnotationSetting.annotationTool.iconName)
                    .font(AppFonts.favoriteIcon)
                    .foregroundColor(
                        isSelected ? AppColors.onPrimary : AppColors.toolUnselected
                    )
            }
        }
        .frame(
            width: AnnotationToolbarLayout.buttonSize,
            height: AnnotationToolbarLayout.buttonSize,
            alignment: .center
        )
        .contentShape(Rectangle())
        .buttonStyle(AppPressableStyle())
        .animation(AppAnimations.easeFast, value: isSelected)
    }

    func isExpandable() -> Bool {
        itemAnnotationSetting.isExpandable
    }

    func getSelectedColor() -> Color {
        Color(itemAnnotationSetting.color)
    }
}

#Preview {
    SingleAnnotationItemView(itemAnnotationSetting: .dummyData())
        .environmentObject(DrawingToolManager.dummyData())
        .background(AppColors.background)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
}

extension AnnotationTool {
    var iconName: String {
        switch self {
        case .none:
            return "nosign"
        case .pen:
            return "pencil.tip"
        case .pencil:
            return "pencil"
        case .highlighter:
            return "highlighter"
        case .text:
            return "textformat"
        case .eraser:
            return "eraser.line.dashed"
        }
    }
}
