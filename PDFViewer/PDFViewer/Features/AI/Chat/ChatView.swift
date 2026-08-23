//
//  ChatView.swift
//  PDFViewer
//

import SwiftUI

struct ChatView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: ChatViewModel
    let onNavigateToPage: (Int) -> Void

    init(documentID: String, onNavigateToPage: @escaping (Int) -> Void) {
        _viewModel = StateObject(wrappedValue: ChatViewModel(documentID: documentID))
        self.onNavigateToPage = onNavigateToPage
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            if viewModel.messages.isEmpty {
                                suggestedPrompts
                            }

                            ForEach(viewModel.messages) { message in
                                messageView(message)
                                    .id(message.id)
                            }

                            if viewModel.state.isLoading {
                                AIStateView(message: viewModel.state.userMessage ?? AppStrings.AI.generating)
                            }

                            if case .error(let message) = viewModel.state {
                                AIErrorView(message: message) {
                                    viewModel.send()
                                }
                            } else if case .unavailable = viewModel.state {
                                AIErrorView(message: AppStrings.AI.unavailable, onRetry: nil)
                            } else if case .unsupported = viewModel.state {
                                AIErrorView(message: AppStrings.AI.unsupported, onRetry: nil)
                            }
                        }
                        .padding(AppSpacing.lg)
                    }
                    .onChange(of: viewModel.messages.count) { _ in
                        if let last = viewModel.messages.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                inputBar
            }
            .navigationTitle(AppStrings.AI.askPDF)
            .navigationBarTitleDisplayMode(.inline)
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

    private var suggestedPrompts: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(AppStrings.AI.suggestedPromptsTitle)
                .font(AppFonts.captionBold)
                .foregroundColor(AppColors.textSecondary)

            ForEach(AppStrings.AI.suggestedPrompts, id: \.self) { prompt in
                Button(prompt) {
                    viewModel.sendSuggestedPrompt(prompt)
                }
                .font(AppFonts.body)
                .foregroundColor(AppColors.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.sm)
                .background(AppColors.cardBackground)
                .cornerRadius(AppSpacing.cornerRadiusMD)
            }
        }
    }

    private func messageView(_ message: ChatMessage) -> some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: AppSpacing.xs) {
            Text(message.text)
                .font(AppFonts.body)
                .foregroundColor(message.role == .user ? AppColors.onPrimary : AppColors.textPrimary)
                .padding(AppSpacing.md)
                .background(message.role == .user ? AppColors.primary : AppColors.cardBackground)
                .cornerRadius(AppSpacing.cornerRadiusMD)
                .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)

            if message.role == .assistant {
                AISourcePagesView(pages: message.sourcePages, onSelectPage: onNavigateToPage)
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: AppSpacing.sm) {
            TextField("Message", text: $viewModel.inputText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)

            Button(AppStrings.Navigation.done) {
                viewModel.send()
            }
            .disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.state.isLoading)
        }
        .padding(AppSpacing.md)
        .background(AppColors.surfaceSecondary)
    }
}
