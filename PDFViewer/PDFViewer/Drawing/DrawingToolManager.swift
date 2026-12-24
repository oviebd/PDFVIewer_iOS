//
//  DrawingToolManager.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 14/6/25.
//

import SwiftUI

/// Every tool keeps its own color and width, also after the app is closed.
final class DrawingToolManager: ObservableObject {
    struct Style: Codable, Equatable {
        var color: String
        var width: CGFloat
    }

    @Published private var styles: [Int: Style]
    /// The tool to start with next time.
    @Published private(set) var lastTool: AnnotationTool

    private let defaults: UserDefaults
    private static let stylesKey = "markupStyles"
    private static let lastToolKey = "markupLastTool"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.stylesKey).flatMap { try? JSONDecoder().decode([Int: Style].self, from: $0) }
        styles = saved ?? [:]
        lastTool = (defaults.object(forKey: Self.lastToolKey) as? Int).flatMap(AnnotationTool.init) ?? .highlighter
    }

    private func style(for tool: AnnotationTool) -> Style {
        styles[tool.rawValue] ?? (tool == .highlighter ? Style(color: MarkupColor.yellow.rawValue, width: 22)
                                                       : Style(color: MarkupColor.black.rawValue, width: 3))
    }

    func color(for tool: AnnotationTool) -> MarkupColor {
        MarkupColor(rawValue: style(for: tool).color) ?? .black
    }

    func setting(for tool: AnnotationTool) -> PDFAnnotationSetting {
        guard tool != .none else { return .noneData() }
        let width = min(max(style(for: tool).width, tool.widths.lowerBound), tool.widths.upperBound)
        return PDFAnnotationSetting(annotationTool: tool, lineWidth: width, color: color(for: tool).uiColor)
    }

    func use(_ tool: AnnotationTool) {
        guard tool != .none, tool != .eraser else { return }
        lastTool = tool
        defaults.set(tool.rawValue, forKey: Self.lastToolKey)
    }

    func set(color: MarkupColor, for tool: AnnotationTool) {
        update(tool) { $0.color = color.rawValue }
    }

    func set(width: CGFloat, for tool: AnnotationTool) {
        update(tool) { $0.width = width }
    }

    private func update(_ tool: AnnotationTool, _ change: (inout Style) -> Void) {
        var style = style(for: tool)
        change(&style)
        styles[tool.rawValue] = style
        defaults.set(try? JSONEncoder().encode(styles), forKey: Self.stylesKey)
    }
}

extension DrawingToolManager {
    static func dummyData() -> DrawingToolManager { DrawingToolManager() }
}
