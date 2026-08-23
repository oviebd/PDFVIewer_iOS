//
//  AnnotationControllerView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 13/5/25.
//

import SwiftUI

struct AnnotationListControllerView: View {
    var annotationSettingItems: [PDFAnnotationSetting]


    var onDrawingToolSelected: ((PDFAnnotationSetting) -> Void)?
    var onPalettePressed: ((PDFAnnotationSetting) -> Void)?
    
    var onBrightnessButtonPresesd: (() -> Void)?

    init(annotationSettingItems: [PDFAnnotationSetting],
         onDrawingToolSelected: ((PDFAnnotationSetting) -> Void)?,
         onPalettePressed: ((PDFAnnotationSetting) -> Void)?) {
        self.annotationSettingItems = annotationSettingItems
        self.onPalettePressed = onPalettePressed
        self.onDrawingToolSelected = onDrawingToolSelected
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(annotationSettingItems, id: \.self) { tool in
                if tool.annotationTool != .none {
                    SingleAnnotationItemView(
                        itemAnnotationSetting: tool,
                        onDrawingToolSelected: { tappedTool in
                            onDrawingToolSelected?(tappedTool)
                        },
                        onPalettePressed: onPalettePressed
                    )
                }
            }
        }
        .frame(height: AnnotationToolbarLayout.segmentHeight, alignment: .center)
    }
}

#Preview {
    AnnotationListControllerView(annotationSettingItems: [],
                                 onDrawingToolSelected: nil,
                                 onPalettePressed: nil)
        .environmentObject(DrawingToolManager.dummyData())
}
