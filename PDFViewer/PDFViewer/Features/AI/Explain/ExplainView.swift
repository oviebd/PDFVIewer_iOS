//
//  ExplainView.swift
//  PDFViewer
//

import SwiftUI

struct ExplainView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = ExplainViewModel()

    let selectedText: String
    let pageNumber: Int
    let documentURL: URL?
    let onAskAboutThis: () -> Void
    let onNavigateToPage: (Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    section(title: AppStrings.AI.selectedTextPreview, content: selectedText)

                    switch viewModel.state {
                    case .idle:
                        AppPrimaryButton(title: AppStrings.AI.explain, isFullWidth: false) {
                            viewModel.explain(documentURL: documentURL)
                        }
                    case .generating:
                        AIStateView(message: AppStrings.AI.generating)
                    case .success(let explanation):
                        section(title: AppStrings.AI.explanation, content: explanation)
                        AISourcePagesView(pages: [pageNumber], onSelectPage: onNavigateToPage)
                        Button(AppStrings.AI.askAboutThis, action: onAskAboutThis)
                            .font(AppFonts.bodyBold)
                    case .empty:
                        AIErrorView(message: AppStrings.AI.emptySelection, onRetry: nil)
                    case .unavailable:
                        AIErrorView(message: AppStrings.AI.unavailable, onRetry: nil)
                    case .unsupported:
                        AIErrorView(message: AppStrings.AI.unsupported, onRetry: nil)
                    case .cancelled:
                        EmptyView()
                    case .error(let message):
                        AIErrorView(message: message) {
                            viewModel.explain(documentURL: documentURL)
                        }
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
            .navigationTitle(AppStrings.AI.explain)
            .navigationBarTitleDisplayMode(.inline)
            .solidNavigationChrome()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.Navigation.close) { dismiss() }
                }
            }
            .onAppear {
                viewModel.configure(
                    selectedText: selectedText,
                    pageNumber: pageNumber,
                    documentURL: documentURL
                )
                viewModel.explain(documentURL: documentURL)
            }
            .onDisappear {
                viewModel.cancel()
            }
        }
    }

    private func section(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(title)
                .sectionHeaderStyle()
            Text(content)
                .font(AppFonts.body)
                .foregroundColor(AppColors.textPrimary)
                .padding(AppSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCardStyle(cornerRadius: AppSpacing.cornerRadiusMD)
        }
    }
}
