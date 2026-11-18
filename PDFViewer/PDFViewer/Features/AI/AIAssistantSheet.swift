//
//  AIAssistantSheet.swift
//  PDFViewer
//

import SwiftUI

enum AIFeatureRoute: Identifiable {
    case explain
    case chat
    case search
    case summarize

    var id: String {
        switch self {
        case .explain: return "explain"
        case .chat: return "chat"
        case .search: return "search"
        case .summarize: return "summarize"
        }
    }
}

struct AIAssistantSheet: View {
    let onSelect: (AIFeatureRoute) -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var contentWidth: CGFloat = 0

    private var gridColumns: [GridItem] {
        DeviceLayout.adaptiveGridColumns(
            availableWidth: contentWidth,
            minimumColumns: DeviceLayout.minimumGridColumns(for: horizontalSizeClass)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(AppStrings.AI.assistantTitle)
                    .font(AppFonts.title2)
                    .foregroundColor(AppColors.textPrimary)
                Text(AppStrings.AI.assistantSubtitle)
                    .subheadlineStyle()
            }

            LazyVGrid(columns: gridColumns, spacing: AppSpacing.sm) {
                aiTile(title: AppStrings.AI.explain, icon: "text.quote", route: .explain)
                aiTile(title: AppStrings.AI.askPDF, icon: "bubble.left.and.bubble.right", route: .chat)
                aiTile(title: AppStrings.AI.smartSearch, icon: AppImages.search, route: .search)
                aiTile(title: AppStrings.AI.summarize, icon: "doc.text", route: .summarize)
            }

            Text(AppStrings.AI.disclaimer)
                .captionStyle()
        }
        .trackContentWidth($contentWidth)
        .padding(AppSpacing.lg)
        .frame(minWidth: DeviceLayout.isRegularWidth(horizontalSizeClass) ? AppSpacing.modalMaxWidth : nil)
        .appScreenBackground()
        .adaptiveAssistantDetents()
    }

    private func aiTile(title: String, icon: String, route: AIFeatureRoute) -> some View {
        Button {
            AppHaptics.light()
            onSelect(route)
        } label: {
            VStack(spacing: AppSpacing.sm) {
                AppIconBadge(systemName: icon, size: AppSpacing.colorIndicatorContainer, iconFont: AppFonts.iconMedium)

                Text(title)
                    .font(AppFonts.bodyBold)
                    .foregroundColor(AppColors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(AppSpacing.md)
            .appCardStyle(cornerRadius: AppSpacing.cornerRadiusLG)
        }
        .buttonStyle(AppPressableStyle())
    }
}

private struct AdaptiveAssistantDetentsModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        if DeviceLayout.isRegularWidth(horizontalSizeClass) {
            content
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            content
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }
}

private extension View {
    func adaptiveAssistantDetents() -> some View {
        modifier(AdaptiveAssistantDetentsModifier())
    }
}

#Preview {
    AIAssistantSheet { _ in }
}
