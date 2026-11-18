//
//  SummarizeView.swift
//  PDFViewer
//

import SwiftUI

struct SummarizeView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: SummarizeViewModel

    let currentPage: Int
    let selectedText: String?
    let onAskAboutThis: () -> Void
    let onNavigateToPage: (Int) -> Void

    init(
        documentID: String,
        documentURL: URL?,
        currentPage: Int,
        selectedText: String?,
        onAskAboutThis: @escaping () -> Void,
        onNavigateToPage: @escaping (Int) -> Void
    ) {
        _viewModel = StateObject(
            wrappedValue: SummarizeViewModel(documentID: documentID, documentURL: documentURL)
        )
        self.currentPage = currentPage
        self.selectedText = selectedText
        self.onAskAboutThis = onAskAboutThis
        self.onNavigateToPage = onNavigateToPage
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    scopeButtons

                    switch viewModel.state {
                    case .preparing:
                        AIStateView(message: AppStrings.AI.preparing)
                    case .generating:
                        AIStateView(message: AppStrings.AI.generating)
                    case .success(let summary):
                        summaryContent(summary)
                    case .empty:
                        AIErrorView(message: AppStrings.AI.emptySelection, onRetry: nil)
                    case .unavailable:
                        AIErrorView(message: AppStrings.AI.unavailable, onRetry: nil)
                    case .unsupported:
                        AIErrorView(message: AppStrings.AI.unsupported, onRetry: nil)
                    case .error(let message):
                        AIErrorView(message: message, onRetry: nil)
                    default:
                        EmptyView()
                    }

                    Text(AppStrings.AI.disclaimer)
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                }
                .readableContentWidth()
                .padding(AppSpacing.lg)
                .frame(maxWidth: .infinity)
            }
            .appScreenBackground()
            .navigationTitle(AppStrings.AI.summarize)
            .navigationBarTitleDisplayMode(.inline)
            .solidNavigationChrome()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.Navigation.close) { dismiss() }
                }
            }
            .onDisappear {
                viewModel.cancel()
            }
        }
    }

    private var scopeButtons: some View {
        VStack(spacing: AppSpacing.sm) {
            scopeButton(AppStrings.AI.currentPage) {
                viewModel.summarizeCurrentPage(currentPage)
            }
            if let selectedText, !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                scopeButton(AppStrings.AI.selectedText) {
                    viewModel.summarizeSelection(selectedText)
                }
            }
            scopeButton(AppStrings.AI.entireDocument) {
                viewModel.summarizeDocument()
            }
        }
    }

    private func scopeButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            AppHaptics.light()
            action()
        }) {
            Text(title)
                .font(AppFonts.bodyBold)
                .foregroundColor(AppColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.md)
                .appCardStyle(cornerRadius: AppSpacing.cornerRadiusMD)
        }
        .buttonStyle(AppPressableStyle())
        .disabled(viewModel.state.isLoading)
    }

    private func summaryContent(_ summary: AISummaryResult) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text(AppStrings.AI.documentSummary)
                .font(AppFonts.title)
                .foregroundColor(AppColors.textPrimary)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(AppStrings.AI.overview)
                    .font(AppFonts.captionBold)
                    .foregroundColor(AppColors.textSecondary)
                Text(summary.overview)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.textPrimary)
            }

            if !summary.keyPoints.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(AppStrings.AI.keyPoints)
                        .font(AppFonts.captionBold)
                        .foregroundColor(AppColors.textSecondary)
                    ForEach(summary.keyPoints, id: \.self) { point in
                        Text("• \(point)")
                            .font(AppFonts.body)
                            .foregroundColor(AppColors.textPrimary)
                    }
                }
            }

            AISourcePagesView(pages: summary.sourcePages, onSelectPage: onNavigateToPage)

            Button(AppStrings.AI.askAboutThis, action: onAskAboutThis)
                .font(AppFonts.bodyBold)
        }
    }
}
