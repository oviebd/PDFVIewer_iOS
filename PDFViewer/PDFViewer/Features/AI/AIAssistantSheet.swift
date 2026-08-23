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

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(AppStrings.AI.assistantTitle)
                    .font(AppFonts.title)
                    .foregroundColor(AppColors.textPrimary)
                Text(AppStrings.AI.assistantSubtitle)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.textSecondary)
            }

            VStack(spacing: AppSpacing.sm) {
                aiButton(title: AppStrings.AI.explain, icon: "text.quote") {
                    onSelect(.explain)
                }
                aiButton(title: AppStrings.AI.askPDF, icon: "bubble.left.and.bubble.right") {
                    onSelect(.chat)
                }
                aiButton(title: AppStrings.AI.smartSearch, icon: AppImages.search) {
                    onSelect(.search)
                }
                aiButton(title: AppStrings.AI.summarize, icon: "doc.text") {
                    onSelect(.summarize)
                }
            }

            Text(AppStrings.AI.disclaimer)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.textTertiary)
        }
        .padding(AppSpacing.lg)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func aiButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: icon)
                    .font(AppFonts.iconMedium)
                    .foregroundColor(AppColors.primary)
                    .frame(width: AppSpacing.xl)
                Text(title)
                    .font(AppFonts.bodyBold)
                    .foregroundColor(AppColors.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(AppFonts.caption)
                    .foregroundColor(AppColors.textTertiary)
            }
            .padding(AppSpacing.md)
            .background(AppColors.cardBackground)
            .cornerRadius(AppSpacing.cornerRadiusMD)
        }
    }
}
