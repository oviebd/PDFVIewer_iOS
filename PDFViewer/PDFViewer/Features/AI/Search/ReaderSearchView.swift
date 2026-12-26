//
//  ReaderSearchView.swift
//  PDFViewer
//

import SwiftUI

struct ReaderSearchView: View {
    @ObservedObject var search: SearchViewModel
    @ObservedObject var viewModel: PDFViewerViewModel
    let onAsk: (String) -> Void
    let onClose: () -> Void

    @FocusState private var isFocused: Bool
    private let canAsk = AIAvailabilityService().currentStatus().canOfferAsk

    private var query: String { search.trimmedQuery }

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                field
                AppTextButton(title: AppStrings.Navigation.done, action: onClose)
            }
            results
        }
        .padding([.horizontal, .top], AppSpacing.md)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.xs) {
                readingScans
                askInstead
            }
        }
        .task(id: query) { await search.searchWhenTypingStops() }
        .task { await search.followReading() }
        .onAppear { if search.query.isEmpty { isFocused = true } }
    }

    private var field: some View {
        HStack(spacing: AppSpacing.xs) {
            Image(systemName: AppImages.search).foregroundColor(AppColors.inkSecondary).accessibilityHidden(true)
            TextField("", text: $search.query, prompt: Text(AppStrings.Viewer.searchPrompt).foregroundStyle(AppColors.inkSecondary))
                .accessibilityLabel(AppStrings.Viewer.searchPrompt)
                .font(AppFonts.body)
                .foregroundColor(AppColors.ink)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !search.query.isEmpty {
                Button { search.query = "" } label: {
                    Image(systemName: AppImages.clear)
                        .foregroundColor(AppColors.inkSecondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppStrings.PDFList.clearSearch)
            }
        }
        .padding(.leading, AppSpacing.md)
        .padding(.trailing, AppSpacing.xs)
        .frame(minHeight: AppSpacing.barHeight)
        .background(AppColors.surface, in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { isFocused = true }
    }

    @ViewBuilder
    private var results: some View {
        switch search.state {
        case .finished where search.results.isEmpty:
            message(AppStrings.Viewer.noMatches(search.searchedText))
        case .finished:
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    section(AppStrings.Viewer.matches(search.results.exact.count, in: viewModel.pdfData.displayTitle), search.results.exact)
                    section(AppStrings.Viewer.relatedPages, search.results.related)
                }
                .padding(.bottom, AppSpacing.md)
            }
            .scrollDismissesKeyboard(.immediately)
        case .failed:
            message(AppStrings.AI.errorGeneric)
        case .searching:
            ProgressView(AppStrings.Viewer.searching).frame(maxHeight: .infinity)
        case .idle:
            message(AppStrings.Viewer.searchHint)
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ results: [AISearchResult]) -> some View {
        if !results.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(title)
                    .sectionHeaderStyle()
                    .lineLimit(1)
                    .padding(.leading, AppSpacing.md)
                    .accessibilityAddTraits(.isHeader)
                LazyVStack(spacing: 0) {
                    ForEach(results) { row($0, isLast: $0.id == results.last?.id) }
                }
                .background(AppColors.surface)
                .clipShape(RoundedRectangle(cornerRadius: AppSpacing.radiusGroup, style: .continuous))
            }
        }
    }

    /// Why a word in a scan may not be found yet.
    @ViewBuilder
    private var readingScans: some View {
        let progress = search.reading
        if progress.stage == .recognizing || progress.stage == .paused {
            Text(progress.stage == .paused ? AppStrings.AI.recognizingPaused(progress.done, of: progress.total)
                                           : AppStrings.AI.recognizing(progress.done, of: progress.total))
                .font(AppFonts.footnote.monospacedDigit())
                .foregroundColor(AppColors.inkSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
                .background(AppColors.ground)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .subheadlineStyle()
            .multilineTextAlignment(.center)
            .padding(AppSpacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func row(_ result: AISearchResult, isLast: Bool) -> some View {
        Button {
            AppHaptics.light()
            search.selected = result.id
            viewModel.open(result)
            onClose()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.sm) {
                Text(result.pageNumber.formatted())
                    .font(AppFonts.documentTitle.monospacedDigit())
                    .foregroundColor(AppColors.accentText)
                    .frame(minWidth: 34, alignment: .leading)
                Text(highlighted(result.snippet))
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                Spacer(minLength: 0)
            }
            .padding(AppSpacing.md)
            .background(search.selected == result.id ? AppColors.accentSoft : .clear)
            .overlay(alignment: .bottom) { if !isLast { Divider().padding(.leading, AppSpacing.md) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(AppStrings.AI.pageLabel(result.pageNumber)). \(result.snippet)")
    }

    private func highlighted(_ snippet: String) -> AttributedString {
        var text = AttributedString(snippet)
        for range in snippet.ranges(ofText: search.searchedText) {
            guard let range = Range(range, in: text) else { continue }
            text[range].backgroundColor = Color(MarkupColor.yellow.uiColor).opacity(0.75)
            text[range].foregroundColor = Color(MarkupColor.black.uiColor)
        }
        return text
    }

    @ViewBuilder
    private var askInstead: some View {
        if canAsk, !query.isEmpty {
            Button { onAsk(query) } label: {
                HStack {
                    Text(AppStrings.Viewer.askInstead(query)).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: AppImages.chevronRight).font(AppFonts.iconSmall)
                }
                .font(AppFonts.documentTitle)
                .foregroundColor(AppColors.accentText)
                .padding(.horizontal, AppSpacing.md)
                .frame(minHeight: AppSpacing.barHeight)
                .background(AppColors.accentSoft, in: Capsule())
            }
            .buttonStyle(AppPressableStyle())
            .padding(.horizontal, AppSpacing.md)
            .padding(.bottom, AppSpacing.xs)
        }
    }
}
