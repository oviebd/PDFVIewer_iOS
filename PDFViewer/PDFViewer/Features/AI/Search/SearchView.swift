//
//  SearchView.swift
//  PDFViewer
//

import SwiftUI

struct DocumentSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: SearchViewModel
    let onSelectResult: (AISearchResult) -> Void

    init(documentID: String, documentURL: URL?, onSelectResult: @escaping (AISearchResult) -> Void) {
        _viewModel = StateObject(wrappedValue: SearchViewModel(documentID: documentID, documentURL: documentURL))
        self.onSelectResult = onSelectResult
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: AppSpacing.md) {
                Picker("Mode", selection: $viewModel.mode) {
                    Text(AppStrings.AI.exact).tag(SearchMode.exact)
                    Text(AppStrings.AI.smart).tag(SearchMode.smart)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, AppSpacing.lg)
                .onChange(of: viewModel.mode) { _ in
                    if !viewModel.query.isEmpty {
                        viewModel.search()
                    }
                }

                HStack(spacing: AppSpacing.sm) {
                    TextField(AppStrings.AI.searchPrompt, text: $viewModel.query)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { viewModel.search() }

                    Button(AppStrings.AI.smartSearch) {
                        viewModel.search()
                    }
                    .disabled(viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, AppSpacing.lg)

                if viewModel.state.isLoading {
                    AIStateView(message: viewModel.state.userMessage ?? AppStrings.AI.retrieving)
                        .padding(.horizontal, AppSpacing.lg)
                }

                List(viewModel.results) { result in
                    Button {
                        AppHaptics.light()
                        onSelectResult(result)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                            Text("\(result.title) — \(AppStrings.AI.pageLabel(result.pageNumber))")
                                .cardTitleStyle()
                            Text(result.snippet)
                                .captionStyle()
                                .lineLimit(2)
                        }
                        .padding(AppSpacing.sm)
                    }
                    .listRowInsets(EdgeInsets(top: AppSpacing.xxs, leading: AppSpacing.listCardInset, bottom: AppSpacing.xxs, trailing: AppSpacing.listCardInset))
                    .listRowSeparator(.hidden)
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                            .fill(AppColors.cardBackground)
                            .padding(.vertical, AppSpacing.xxs)
                    )
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)

                if case .empty = viewModel.state {
                    Text(AppStrings.AI.noResults)
                        .font(AppFonts.body)
                        .foregroundColor(AppColors.textSecondary)
                        .padding()
                }
            }
            .readableContentWidth()
            .frame(maxWidth: .infinity)
            .appScreenBackground()
            .navigationTitle(AppStrings.AI.smartSearch)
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
}
