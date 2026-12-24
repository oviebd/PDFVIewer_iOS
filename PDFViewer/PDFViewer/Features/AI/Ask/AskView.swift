//
//  AskView.swift
//  PDFViewer
//
//  Half-height sheet on iPhone, panel next to the page on iPad.
//

import SwiftUI

struct AskView: View {
    @ObservedObject var ask: AskViewModel
    @ObservedObject var viewModel: PDFViewerViewModel
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: AppStrings.AI.ask, onClose: onClose)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.md)
            conversation
            composer
        }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    if ask.messages.isEmpty {
                        Text(AppStrings.AI.intro).subheadlineStyle()
                    }
                    ForEach(ask.messages) { message($0).id($0.id) }
                    if let progress = ask.progress {
                        HStack(spacing: AppSpacing.sm) {
                            ProgressView()
                            Text(progress).subheadlineStyle()
                        }
                    }
                    if let failure = ask.failure { failed(failure) }
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, AppSpacing.sm)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear { proxy.scrollTo("end") }
            .onChange(of: ask.messages.count) {
                // An answer starts at its first line, not at its last.
                let last = ask.messages.last
                withAnimation(reduceMotion ? nil : AppAnimations.smoothSpring) {
                    if last?.role == .assistant, let id = last?.id { proxy.scrollTo(id, anchor: .top) } else { proxy.scrollTo("end") }
                }
                if let last, last.role == .assistant { AccessibilityNotification.Announcement(last.text).post() }
            }
            .onChange(of: ask.failure) { withAnimation { proxy.scrollTo("end") } }
        }
    }

    @ViewBuilder
    private func message(_ message: ChatMessage) -> some View {
        if message.role == .user {
            Text(message.text)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.onPrimary)
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
                .background(AppColors.accent, in: UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 5,
                                                                        topTrailingRadius: 20, style: .continuous))
                .padding(.leading, AppSpacing.xxxl)
                .frame(maxWidth: .infinity, alignment: .trailing)
        } else {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text(message.text)
                    .font(AppFonts.subheadline)
                    .lineSpacing(3)
                    .foregroundColor(AppColors.ink)
                    .textSelection(.enabled)
                if !message.sourcePages.isEmpty { pages(message.sourcePages) }
            }
        }
    }

    /// Jumps to the page and leaves the answer open.
    private func pages(_ pages: [Int]) -> some View {
        FlowLayout(spacing: AppSpacing.xs) {
            ForEach(pages, id: \.self) { page in
                Button {
                    AppHaptics.light()
                    viewModel.jumpToPage(page)
                } label: {
                    HStack(spacing: AppSpacing.xs) {
                        RibbonShape(notch: 4).fill(AppColors.ribbon).frame(width: 8, height: 14)
                        Text(AppStrings.AI.pageLabel(page)).font(AppFonts.footnote.weight(.semibold)).foregroundColor(AppColors.accentText)
                    }
                    .padding(.horizontal, AppSpacing.sm)
                    .frame(minHeight: 36)
                    .background(AppColors.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle().inset(by: -4))
                }
                .buttonStyle(AppPressableStyle())
            }
        }
    }

    private func failed(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(text).font(AppFonts.subheadline).foregroundColor(AppColors.ink)
            AppTextButton(title: AppStrings.AI.tryAgain, action: ask.retry)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppSpacing.md)
        .padding(.top, AppSpacing.sm)
        .background(AppColors.fill, in: RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous))
    }

    // MARK: - Asking

    private var composer: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppSpacing.xs) {
                    suggestion(AppStrings.AI.summarizePage) { ask.summarizePage(viewModel.currentPage) }
                    suggestion(AppStrings.AI.explainSimply) {
                        if let selected = viewModel.currentSelectedText() {
                            ask.explain(selected, page: viewModel.actions.selectedPageNumber)
                        } else {
                            ask.explainPage(viewModel.currentPage)
                        }
                    }
                    if ask.messages.isEmpty {
                        suggestion(AppStrings.AI.whatIsItAbout, action: ask.summarizeDocument)
                    }
                }
                .padding(.horizontal, AppSpacing.md)
            }
            .disabled(ask.isWorking)
            .opacity(ask.isWorking ? 0.5 : 1)

            HStack(alignment: .bottom, spacing: AppSpacing.xs) {
                TextField("", text: $ask.input, prompt: Text(AppStrings.AI.placeholder).foregroundStyle(AppColors.inkSecondary), axis: .vertical)
                    .accessibilityLabel(AppStrings.AI.placeholder)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(1 ... 4)
                    .submitLabel(.send)
                    .onSubmit(ask.send)
                    .padding(.vertical, 11)
                sendButton
            }
            .padding(.leading, AppSpacing.md)
            .padding(.trailing, 3)
            .background(AppColors.surface, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).stroke(AppColors.separator.opacity(0.6), lineWidth: AppSpacing.borderNormal))
            .padding(.horizontal, AppSpacing.md)

            Text(AppStrings.AI.disclaimer)
                .font(AppFonts.metadata)
                .foregroundColor(AppColors.inkSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppSpacing.md)
        }
        .padding(.vertical, AppSpacing.sm)
    }

    private var sendButton: some View {
        let isEmpty = ask.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return Button {
            AppHaptics.light()
            ask.isWorking ? ask.cancel() : ask.send()
        } label: {
            Image(systemName: ask.isWorking ? "stop.fill" : AppImages.send)
                .font(AppFonts.iconMedium)
                .foregroundColor(AppColors.onPrimary)
                .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                .background(AppColors.accent, in: Circle())
        }
        .buttonStyle(AppPressableStyle())
        .disabled(isEmpty && !ask.isWorking)
        .opacity(isEmpty && !ask.isWorking ? 0.4 : 1)
        .accessibilityLabel(ask.isWorking ? AppStrings.AI.stop : AppStrings.AI.send)
        .padding(.vertical, 3)
    }

    private func suggestion(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            Text(title)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.ink)
                .padding(.horizontal, AppSpacing.md)
                .frame(minHeight: 40)
                .background(AppColors.surface, in: Capsule())
                .overlay(Capsule().stroke(AppColors.separator.opacity(0.6), lineWidth: AppSpacing.borderNormal))
        }
        .buttonStyle(AppPressableStyle())
    }
}

/// Lays views out like words, starting a new line when one is full.
struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, in: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, in: bounds.width).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, in width: CGFloat) -> (size: CGSize, frames: [CGRect]) {
        var (x, y, lineHeight, widest) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
        let frames = subviews.map { subview in
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { (x, y, lineHeight) = (0, y + lineHeight + spacing, 0) }
            let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, frame.maxX)
            return frame
        }
        return (CGSize(width: widest, height: y + lineHeight), frames)
    }
}
