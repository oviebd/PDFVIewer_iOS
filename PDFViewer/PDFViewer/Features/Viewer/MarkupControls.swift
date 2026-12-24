//
//  MarkupControls.swift
//  PDFViewer
//
//  Pens, colors and widths: a tray at the bottom on iPhone, a bar at the top on iPad.
//

import SwiftUI

struct MarkupTray: View {
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager
    @State private var showsWidth = false

    /// The tool the colors belong to. The eraser has none.
    private var styledTool: AnnotationTool { markup.tool.hasColor ? markup.tool : tools.lastTool }

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            if showsWidth, markup.tool.hasColor {
                WidthSlider(markup: markup, tools: tools)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            HStack(spacing: 0) {
                ColorRow(markup: markup, tools: tools)
                Spacer(minLength: AppSpacing.xs)
                Button {
                    AppHaptics.light()
                    withAnimation(AppAnimations.quickSpring) { showsWidth.toggle() }
                } label: {
                    LineSample(setting: tools.setting(for: styledTool))
                        .frame(width: 64, height: AppSpacing.iconButtonSize)
                        .background(showsWidth ? AppColors.accentSoft : AppColors.fill, in: Capsule())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityLabel(AppStrings.Markup.width)
                .disabled(!markup.tool.hasColor)
                .opacity(markup.tool.hasColor ? 1 : 0.35)
            }
            HStack(spacing: AppSpacing.xs) {
                ForEach(AnnotationTool.all, id: \.self) { tool in
                    let isSelected = tool == markup.tool
                    Button {
                        AppHaptics.selection()
                        markup.select(tool, in: tools)
                    } label: {
                        VStack(spacing: AppSpacing.xxs) {
                            Image(systemName: tool.iconName).font(AppFonts.iconMedium)
                            Text(tool.title).font(AppFonts.metadata).fontWeight(isSelected ? .semibold : .regular)
                        }
                        .foregroundColor(isSelected ? AppColors.accentText : AppColors.ink)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background { if isSelected { RoundedRectangle(cornerRadius: 18, style: .continuous).fill(AppColors.accentSoft) } }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AppPressableStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(AppSpacing.md)
        .background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 18, y: 6)
    }
}

struct MarkupToolbar: View {
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager
    @State private var showsStyle = false

    private var styledTool: AnnotationTool { markup.tool.hasColor ? markup.tool : tools.lastTool }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AnnotationTool.all, id: \.self) { tool in
                BarIcon(systemName: tool.iconName, label: tool.title, isSelected: tool == markup.tool) {
                    // Tapping the selected tool puts it away.
                    tool == markup.tool ? markup.finish() : markup.select(tool, in: tools)
                }
            }
            Button {
                AppHaptics.light()
                if !markup.tool.hasColor { markup.select(tools.lastTool, in: tools) }
                showsStyle = true
            } label: {
                Circle()
                    .fill(Color(tools.color(for: styledTool).uiColor))
                    .overlay(Circle().stroke(AppColors.inkSecondary.opacity(0.5), lineWidth: AppSpacing.borderNormal))
                    .frame(width: 24, height: 24)
                    .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AppPressableStyle())
            .accessibilityLabel(AppStrings.Markup.colorAndWidth)
            .accessibilityValue(tools.color(for: styledTool).title)
            .popover(isPresented: $showsStyle) {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    ColorRow(markup: markup, tools: tools)
                    WidthSlider(markup: markup, tools: tools)
                }
                .padding(AppSpacing.lg)
                .frame(width: 280)
                .background(AppColors.ground.ignoresSafeArea())
            }
            Divider().frame(height: 22).padding(.horizontal, AppSpacing.xxs)
            UndoRedoButtons(markup: markup)
        }
        .fixedSize()
        .padding(.horizontal, AppSpacing.xxs)
        .floatingChrome()
    }
}

private struct ColorRow: View {
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MarkupColor.allCases) { color in
                let isSelected = markup.tool.hasColor && tools.color(for: markup.tool) == color
                Button {
                    AppHaptics.selection()
                    markup.set(color: color, in: tools)
                } label: {
                    Circle()
                        .fill(Color(color.uiColor))
                        .overlay(Circle().stroke(AppColors.inkSecondary.opacity(0.5), lineWidth: AppSpacing.borderNormal))
                        .frame(width: 27, height: 27)
                        .padding(3)
                        .overlay { if isSelected { Circle().stroke(AppColors.ink, lineWidth: 2) } }
                        .frame(maxWidth: AppSpacing.iconButtonSize)
                        .frame(height: AppSpacing.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityLabel(color.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

private struct WidthSlider: View {
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager

    var body: some View {
        let setting = tools.setting(for: markup.tool.hasColor ? markup.tool : tools.lastTool)
        HStack(spacing: AppSpacing.sm) {
            Slider(value: Binding(get: { setting.lineWidth }, set: { markup.set(width: $0, in: tools) }),
                   in: setting.annotationTool.widths)
                .tint(AppColors.accentText)
                .accessibilityLabel(AppStrings.Markup.width)
            LineSample(setting: setting).frame(width: 40, height: 40)
        }
    }
}

/// A short stroke in the color and width of the tool.
private struct LineSample: View {
    let setting: PDFAnnotationSetting

    var body: some View {
        Capsule()
            .fill(Color(setting.color))
            .overlay(Capsule().stroke(AppColors.inkSecondary.opacity(0.5), lineWidth: AppSpacing.borderThin))
            .frame(width: 32, height: min(28, max(2, setting.lineWidth * 0.7)))
            .accessibilityHidden(true)
    }
}
