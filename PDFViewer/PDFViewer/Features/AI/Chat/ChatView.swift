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
                                    .transition(AppAnimations.fadeScale)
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
                        .animation(AppAnimations.smoothSpring, value: viewModel.messages.count)
                    }
                    .onChange(of: viewModel.messages.count) { _ in
                        if let last = viewModel.messages.last {
                            withAnimation(AppAnimations.smoothSpring) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                inputBar
            }
            .readableContentWidth()
            .frame(maxWidth: .infinity)
            .appScreenBackground()
            .navigationTitle(AppStrings.AI.askPDF)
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

    private var suggestedPrompts: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text(AppStrings.AI.suggestedPromptsTitle)
                .sectionHeaderStyle()

            FlowLayout(spacing: AppSpacing.xs) {
                ForEach(AppStrings.AI.suggestedPrompts, id: \.self) { prompt in
                    Button(prompt) {
                        AppHaptics.light()
                        viewModel.sendSuggestedPrompt(prompt)
                    }
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.primary)
                    .padding(.horizontal, AppSpacing.sm)
                    .padding(.vertical, AppSpacing.xs)
                    .background(AppColors.brandSurface)
                    .clipShape(Capsule())
                }
            }
        }
    }

    private func messageView(_ message: ChatMessage) -> some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: AppSpacing.xs) {
            Text(message.text)
                .font(AppFonts.body)
                .foregroundColor(message.role == .user ? AppColors.onPrimary : AppColors.textPrimary)
                .padding(AppSpacing.md)
                .background(
                    message.role == .user
                        ? AnyShapeStyle(LinearGradient(colors: AppColors.primaryGradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(AppColors.chatBubbleAssistant)
                )
                .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
                .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)

            if message.role == .assistant {
                AISourcePagesView(pages: message.sourcePages, onSelectPage: onNavigateToPage)
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: AppSpacing.sm) {
            TextField(AppStrings.AI.messagePlaceholder, text: $viewModel.inputText, axis: .vertical)
                .font(AppFonts.body)
                .padding(AppSpacing.sm)
                .background(AppColors.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
                .lineLimit(1...4)

            SolidCircleButton(size: AppSpacing.iconButtonSize, backgroundColor: AppColors.primary) {
                viewModel.send()
            } label: {
                Image(systemName: "arrow.up")
                    .font(AppFonts.iconMedium)
                    .foregroundColor(AppColors.onPrimary)
            }
            .disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.state.isLoading)
            .opacity(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
        }
        .padding(AppSpacing.md)
        .background(AppColors.elevatedSurface)
        .overlay(alignment: .top) { Divider() }
    }
}

// Re-export FlowLayout for ChatView suggested prompts
private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: proposal, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var frames: [CGRect] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), frames)
    }
}
