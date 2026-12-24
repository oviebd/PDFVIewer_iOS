//
//  PDFDrawer.swift
//  PDFViewer
//
//  The markup tools and their settings.
//

import PencilKit
import SwiftUI

enum AnnotationTool: Int {
    case none = -1
    case pen = 2
    case pencil = 4
    case highlighter = 3
    case text = 5
    case eraser = 0

    /// The tools in the toolbar, in order.
    static let all: [AnnotationTool] = [.pen, .highlighter, .eraser]

    var title: String {
        switch self {
        case .none, .text: return ""
        case .pen, .pencil: return AppStrings.Markup.pen
        case .highlighter: return AppStrings.Markup.highlight
        case .eraser: return AppStrings.Markup.erase
        }
    }

    var iconName: String {
        switch self {
        case .none, .text: return "nosign"
        case .pen, .pencil: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .eraser: return "eraser"
        }
    }

    /// Thinnest and thickest line on offer.
    var widths: ClosedRange<CGFloat> {
        self == .highlighter ? 6 ... 40 : 1 ... 16
    }

    var hasColor: Bool { self == .pen || self == .pencil || self == .highlighter }
}

struct PDFAnnotationSetting: Equatable {
    var annotationTool: AnnotationTool
    var lineWidth: CGFloat
    var color: UIColor

    static func noneData() -> PDFAnnotationSetting {
        PDFAnnotationSetting(annotationTool: .none, lineWidth: 0, color: .clear)
    }

    var inkingTool: PKTool? {
        switch annotationTool {
        case .pen: return PKInkingTool(.pen, color: color, width: lineWidth)
        case .pencil: return PKInkingTool(.pencil, color: color, width: lineWidth)
        case .highlighter: return PKInkingTool(.marker, color: color, width: lineWidth)
        case .eraser: return PKEraserTool(.vector)
        case .none, .text: return nil
        }
    }
}

/// The five markup colors.
enum MarkupColor: String, CaseIterable, Identifiable {
    case yellow, green, blue, pink, black

    var id: String { rawValue }

    var uiColor: UIColor {
        switch self {
        case .yellow: return UIColor(red: 1, green: 0.827, blue: 0.231, alpha: 1)
        case .green: return UIColor(red: 0.42, green: 0.8, blue: 0.573, alpha: 1)
        case .blue: return UIColor(red: 0.4, green: 0.63, blue: 0.96, alpha: 1)
        case .pink: return UIColor(red: 0.95, green: 0.45, blue: 0.55, alpha: 1)
        case .black: return UIColor(red: 0.082, green: 0.09, blue: 0.169, alpha: 1)
        }
    }

    var title: String {
        switch self {
        case .yellow: return AppStrings.Markup.yellow
        case .green: return AppStrings.Markup.green
        case .blue: return AppStrings.Markup.blue
        case .pink: return AppStrings.Markup.pink
        case .black: return AppStrings.Markup.black
        }
    }
}
