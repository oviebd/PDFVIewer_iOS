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
    /// Called when a page was opened from here, to make room for it.
    var onShowPage: () -> Void = {}
    let onClose: () -> Void

    @FocusState private var isTyping: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The answer that was last brought into view. It should not move again while you read it.
    @State private var shownAnswer: UUID?

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: AppStrings.AI.ask, onClose: onClose)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.md)
            conversation
            composer.layoutPriority(1) // the conversation scrolls, this can't
        }
        .task { await ask.prepare(at: viewModel.currentPage) }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    if ask.messages.isEmpty {
                        Text(AppStrings.AI.intro).subheadlineStyle()
                    }
                    ForEach(ask.messages) { message($0).id($0.id) }
                    if let draft = ask.draft { message(draft).id(draft.id) } else if let progress = ask.progress {
                        HStack(spacing: AppSpacing.sm) {
                            ProgressView()
                            Text(progress).subheadlineStyle()
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if let failure = ask.failure { failed(failure) }
                    // Several lines in very large text, so there it scrolls away with the answers.
                    if typeSize.isAccessibilitySize { disclaimer }
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, AppSpacing.sm)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear { if !ask.messages.isEmpty { proxy.scrollTo("end") } }
            .onChange(of: ask.draft?.id) { ask.draft.map { show($0, with: proxy) } }
            .onChange(of: ask.messages.count) {
                guard let last = ask.messages.last else { return }
                show(last, with: proxy)
                if last.role == .assistant { AccessibilityNotification.Announcement(last.text).post() }
            }
            .onChange(of: ask.failure) {
                withAnimation(reduceMotion ? nil : AppAnimations.smoothSpring) { proxy.scrollTo("end") }
                if let failure = ask.failure { AccessibilityNotification.Announcement(failure.message).post() }
            }
        }
    }

    /// An answer starts at its first line, not at its last.
    private func show(_ message: ChatMessage, with proxy: ScrollViewProxy) {
        guard message.id != shownAnswer else {
            // Its page link comes last. A short answer has room for both.
            if message.text.count < 200, !typeSize.isAccessibilitySize { withAnimation(reduceMotion ? nil : AppAnimations.smoothSpring) { proxy.scrollTo("end") } }
            return
        }
        if message.role == .assistant { shownAnswer = message.id }
        withAnimation(reduceMotion ? nil : AppAnimations.smoothSpring) {
            if message.role == .assistant { proxy.scrollTo(message.id, anchor: .top) } else { proxy.scrollTo("end") }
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
                    // Selectable text would swallow the drags that scroll the answer.
                    .contextMenu {
                        Button(AppStrings.AI.copy, systemImage: "doc.on.doc") { UIPasteboard.general.string = message.text }
                    } preview: {
                        Text(message.text)
                            .font(AppFonts.subheadline)
                            .lineSpacing(3)
                            .foregroundColor(AppColors.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(width: 300, alignment: .leading)
                            .padding(AppSpacing.md)
                            .background(AppColors.surface)
                    }
                if let note = message.note { Text(note).font(AppFonts.footnote).foregroundColor(AppColors.inkSecondary) }
                if message.place == .cloud {
                    Text(AppStrings.AI.answeredInCloud).font(AppFonts.footnote).foregroundColor(AppColors.inkSecondary)
                }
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
                    isTyping = false
                    viewModel.jumpToPage(page)
                    onShowPage()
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

    private func failed(_ error: AIError) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(error.message).font(AppFonts.subheadline).foregroundColor(AppColors.ink)
            if error.canTryAgain {
                AppTextButton(title: AppStrings.AI.tryAgain, action: ask.retry)
            } else {
                Color.clear.frame(height: AppSpacing.sm)
            }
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
                    summarizeMenu
                    suggestion(AppStrings.AI.explainSimply) {
                        if let selected = viewModel.currentSelectedText() {
                            ask.explain(selected, page: viewModel.actions.selectedPageNumber)
                        } else {
                            ask.explainPage(viewModel.currentPage)
                        }
                    }
                    if ask.messages.isEmpty {
                        suggestion(AppStrings.AI.whatIsItAbout) { summarize(wholeScope) }
                    }
                }
                .padding(.horizontal, AppSpacing.md)
            }
            .fixedSize(horizontal: false, vertical: true) // large text would be cut off
            .disabled(ask.isWorking)
            .opacity(ask.isWorking ? 0.5 : 1)

            HStack(alignment: .bottom, spacing: AppSpacing.xs) {
                TextField("", text: $ask.input, prompt: Text(AppStrings.AI.placeholder).foregroundStyle(AppColors.inkSecondary), axis: .vertical)
                    .accessibilityLabel(AppStrings.AI.placeholder)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(1 ... 4)
                    .submitLabel(.send)
                    .focused($isTyping)
                    .onSubmit(send)
                    .padding(.vertical, 11)
                sendButton
            }
            .padding(.leading, AppSpacing.md)
            .padding(.trailing, 3)
            .background(AppColors.surface, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).stroke(AppColors.separator.opacity(0.6), lineWidth: AppSpacing.borderNormal))
            .padding(.horizontal, AppSpacing.md)

            if !typeSize.isAccessibilitySize { disclaimer.padding(.horizontal, AppSpacing.md) }
        }
        .padding(.vertical, AppSpacing.sm)
    }

    private var disclaimer: some View {
        Text(CloudModel.isOn ? AppStrings.AI.cloudDisclaimer : AppStrings.AI.disclaimer)
            .font(AppFonts.metadata)
            .foregroundColor(AppColors.inkSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    /// Puts the keyboard away, so that there is room for the answer.
    private func send() {
        isTyping = false
        ask.send(on: viewModel.currentPage)
    }

    private var sendButton: some View {
        let isEmpty = ask.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return Button {
            AppHaptics.light()
            ask.isWorking ? ask.stop() : send()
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
            suggestionLabel(title)
        }
        .buttonStyle(AppPressableStyle())
    }

    private func suggestionLabel(_ title: String) -> some View {
        Text(title)
            .font(AppFonts.subheadline)
            .foregroundColor(AppColors.ink)
            .padding(.horizontal, AppSpacing.md)
            .frame(minHeight: 40)
            .background(AppColors.surface, in: Capsule())
            .overlay(Capsule().stroke(AppColors.separator.opacity(0.6), lineWidth: AppSpacing.borderNormal))
    }

    // MARK: - Summaries

    private var summarizeMenu: some View {
        let chapters = viewModel.chapters
        return Menu {
            Button(AppStrings.AI.thisPage) { summarize(.page(viewModel.currentPage)) }
            if let chapter = Chapter.current(in: chapters, at: viewModel.currentPage) {
                Button(chapter.title) { summarize(.pages(chapter.pages, title: chapter.title)) }
            } else if ask.isLongDocument {
                let pages = viewModel.currentPage ... max(viewModel.currentPage, min(viewModel.pageCount, viewModel.currentPage + 19))
                Button(AppStrings.AI.pages(pages)) { summarize(.pages(pages, title: nil)) }
            }
            if chapters.count > 1 {
                Menu(AppStrings.AI.chooseChapter) { ChapterMenu(chapters: chapters) { summarize(.pages($0.pages, title: $0.title)) } }
            }
            Button(ask.isLongDocument ? AppStrings.AI.quickOverview : AppStrings.AI.wholeDocument) { summarize(wholeScope) }
        } label: {
            suggestionLabel(AppStrings.AI.summarize)
        }
        .buttonStyle(AppPressableStyle())
    }

    /// Reading a whole book takes many minutes, so a long one is judged by its beginning.
    private var wholeScope: SummaryScope {
        ask.isLongDocument ? .overview(contents: Chapter.titles(of: viewModel.chapters)) : .document
    }

    private func summarize(_ scope: SummaryScope) {
        AppHaptics.light()
        ask.summarize(scope, on: viewModel.currentPage)
    }
}

/// Chapters to choose from. One that is too long to summarize in a few minutes opens its sections instead.
private struct ChapterMenu: View {
    let chapters: [Chapter]
    let onSelect: (Chapter) -> Void

    var body: some View {
        ForEach(chapters) { chapter in
            if chapter.isLong, !chapter.sections.isEmpty {
                Menu(chapter.title) { ChapterMenu(chapters: chapter.sections, onSelect: onSelect) }
            } else {
                Button(chapter.title) { onSelect(chapter) }
            }
        }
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
