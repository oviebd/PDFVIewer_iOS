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

    private let columns = [
        GridItem(.flexible(), spacing: AppSpacing.sm),
        GridItem(.flexible(), spacing: AppSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(AppStrings.AI.assistantTitle)
                    .font(AppFonts.title2)
                    .foregroundColor(AppColors.textPrimary)
                Text(AppStrings.AI.assistantSubtitle)
                    .subheadlineStyle()
            }

            LazyVGrid(columns: columns, spacing: AppSpacing.sm) {
                aiTile(title: AppStrings.AI.explain, icon: "text.quote", route: .explain)
                aiTile(title: AppStrings.AI.askPDF, icon: "bubble.left.and.bubble.right", route: .chat)
                aiTile(title: AppStrings.AI.smartSearch, icon: AppImages.search, route: .search)
                aiTile(title: AppStrings.AI.summarize, icon: "doc.text", route: .summarize)
            }

            Text(AppStrings.AI.disclaimer)
                .captionStyle()
        }
        .padding(AppSpacing.lg)
        .appScreenBackground()
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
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

#Preview {
    AIAssistantSheet { _ in }
}
