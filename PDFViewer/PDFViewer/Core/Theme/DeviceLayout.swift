//
//  DeviceLayout.swift
//  PDFViewer
//
//  Adaptive layout helpers for iPhone and iPad.
//

import SwiftUI

enum DeviceLayout {
    static func isRegularWidth(_ sizeClass: UserInterfaceSizeClass?) -> Bool {
        sizeClass == .regular
    }

    static func adaptiveGridColumns(
        availableWidth: CGFloat,
        minItemWidth: CGFloat = AppSpacing.gridItemMinWidth,
        spacing: CGFloat = AppSpacing.sm,
        minimumColumns: Int = 2,
        maximumColumns: Int = 5
    ) -> [GridItem] {
        guard availableWidth > 0 else {
            return Array(repeating: GridItem(.flexible(), spacing: spacing), count: minimumColumns)
        }

        let horizontalPadding = AppSpacing.listCardInset * 2
        let usableWidth = max(0, availableWidth - horizontalPadding)
        let estimatedColumns = Int((usableWidth + spacing) / (minItemWidth + spacing))
        let columnCount = min(maximumColumns, max(minimumColumns, estimatedColumns))

        return Array(repeating: GridItem(.flexible(), spacing: spacing), count: columnCount)
    }

    static func minimumGridColumns(for sizeClass: UserInterfaceSizeClass?) -> Int {
        isRegularWidth(sizeClass) ? 3 : 2
    }
}

// MARK: - View Extensions

extension View {
    func readableContentWidth(_ maxWidth: CGFloat = AppSpacing.contentMaxWidth) -> some View {
        modifier(ReadableContentWidthModifier(maxWidth: maxWidth))
    }

    func adaptiveModalWidth(_ maxWidth: CGFloat = AppSpacing.modalMaxWidth) -> some View {
        modifier(AdaptiveModalWidthModifier(maxWidth: maxWidth))
    }

    func adaptiveSheetDetents(compactHeight: CGFloat = 250) -> some View {
        modifier(AdaptiveSheetDetentsModifier(compactHeight: compactHeight))
    }

    func adaptiveSheet<SheetContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping () -> SheetContent
    ) -> some View {
        modifier(AdaptiveSheetModifier(isPresented: isPresented, sheetContent: content))
    }

    func adaptiveSheet<Item: Identifiable, SheetContent: View>(
        item: Binding<Item?>,
        @ViewBuilder content: @escaping (Item) -> SheetContent
    ) -> some View {
        modifier(AdaptiveIdentifiableSheetModifier(item: item, sheetContent: content))
    }

    func adaptiveFeatureSheetDetents() -> some View {
        modifier(AdaptiveFeatureSheetDetentsModifier())
    }
}

private struct ReadableContentWidthModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content
                .frame(maxWidth: maxWidth)
                .frame(maxWidth: .infinity)
        } else {
            content
        }
    }
}

private struct AdaptiveModalWidthModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        content.frame(maxWidth: DeviceLayout.isRegularWidth(horizontalSizeClass) ? maxWidth : .infinity)
    }
}

private struct AdaptiveSheetDetentsModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let compactHeight: CGFloat

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            content
                .presentationDetents([.height(compactHeight)])
                .presentationDragIndicator(.visible)
        }
    }
}

private struct AdaptiveSheetModifier<SheetContent: View>: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var isPresented: Bool
    @ViewBuilder var sheetContent: () -> SheetContent

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content.popover(isPresented: $isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                sheetContent()
                    .frame(minWidth: AppSpacing.modalMaxWidth)
            }
        } else {
            content.sheet(isPresented: $isPresented, content: sheetContent)
        }
    }
}

private struct AdaptiveIdentifiableSheetModifier<Item: Identifiable, SheetContent: View>: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var item: Item?
    @ViewBuilder var sheetContent: (Item) -> SheetContent

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content.popover(item: $item, attachmentAnchor: .rect(.bounds), arrowEdge: .top) { value in
                sheetContent(value)
                    .frame(minWidth: AppSpacing.modalMaxWidth)
            }
        } else {
            content.sheet(item: $item, content: sheetContent)
        }
    }
}

private struct AdaptiveFeatureSheetDetentsModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}

private struct ContentWidthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

extension View {
    func trackContentWidth(_ width: Binding<CGFloat>) -> some View {
        background {
            GeometryReader { geometry in
                Color.clear
                    .preference(key: ContentWidthPreferenceKey.self, value: geometry.size.width)
            }
        }
        .onPreferenceChange(ContentWidthPreferenceKey.self) { newWidth in
            width.wrappedValue = newWidth
        }
    }
}
