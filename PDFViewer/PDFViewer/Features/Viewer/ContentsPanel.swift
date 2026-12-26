//
//  ContentsPanel.swift
//  PDFViewer
//
//  The table of contents, page pictures and going to a page number.
//

import PDFKit
import SwiftUI

private enum ContentsTab { case contents, pages }

/// iPhone sheet.
struct ContentsPanel: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    var startsAtPageField = false
    let onClose: () -> Void

    @State private var tab = ContentsTab.contents

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            PanelHeader(title: viewModel.pdfData.displayTitle, onClose: onClose)
                .padding(.horizontal, AppSpacing.lg)
            ContentsBrowser(viewModel: viewModel, tab: $tab) { page in
                viewModel.jumpToPage(page)
                onClose()
            }
        }
        .padding(.top, AppSpacing.lg)
        .safeAreaInset(edge: .bottom) {
            GoToPageBar(viewModel: viewModel, startsFocused: startsAtPageField, onDone: onClose)
                .background(AppColors.surface, in: Capsule())
                .overlay(Capsule().stroke(AppColors.separator.opacity(0.5), lineWidth: AppSpacing.borderThin))
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
        }
    }
}

/// Next to the page on iPad. Documents without a table of contents get a strip of pages.
struct ReaderSidebar: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    @State private var tab = ContentsTab.contents

    var body: some View {
        ContentsBrowser(viewModel: viewModel, tab: $tab, isStrip: viewModel.outline.isEmpty, onSelect: viewModel.jumpToPage)
            .frame(width: viewModel.outline.isEmpty ? 132 : 290)
    }
}

private struct ContentsBrowser: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    @Binding var tab: ContentsTab
    var isStrip = false
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(spacing: AppSpacing.sm) {
            if !viewModel.outline.isEmpty {
                AppSegments(options: [(.contents, AppStrings.Viewer.contents), (.pages, AppStrings.Viewer.pages)], selection: $tab)
                    .padding(.horizontal, AppSpacing.md)
            }
            if viewModel.outline.isEmpty || tab == .pages {
                PagesGrid(viewModel: viewModel, columns: isStrip ? 1 : nil, onSelect: onSelect)
            } else {
                OutlineList(viewModel: viewModel, onSelect: onSelect)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Table of contents

private struct OutlineList: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    let onSelect: (Int) -> Void
    @State private var expanded: Set<Int> = []
    @State private var isCurrentShown = false

    private var visible: [OutlineEntry] {
        viewModel.outline.filter { $0.id == $0.chapter || expanded.contains($0.chapter) }
    }

    /// The deepest line on screen that covers the current page.
    private var current: Int? {
        visible.last { $0.page <= viewModel.currentPage }?.id
    }

    var body: some View {
        let chaptersWithSections = Set(viewModel.outline.lazy.filter { $0.id != $0.chapter }.map(\.chapter))
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visible) { entry in
                        row(entry, hasSections: entry.id == entry.chapter && chaptersWithSections.contains(entry.id))
                            .id(entry.id)
                            .onAppear { if entry.id == current { isCurrentShown = true } }
                    }
                }
                .padding(.horizontal, AppSpacing.xs)
                .padding(.bottom, AppSpacing.md)
            }
            .onAppear(perform: openCurrentChapter)
            .task {
                // While the sheet is still opening, a far line is not reached, or only halfway.
                for _ in 1 ... 30 where !isCurrentShown && !Task.isCancelled {
                    if let current { proxy.scrollTo(current, anchor: .center) }
                    try? await Task.sleep(for: .milliseconds(100))
                }
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled, let current { proxy.scrollTo(current, anchor: .center) }
            }
            .onChange(of: viewModel.section(forPage: viewModel.currentPage)?.chapter) {
                withAnimation(AppAnimations.easeFast) { openCurrentChapter() }
            }
        }
    }

    private func openCurrentChapter() {
        if let chapter = viewModel.section(forPage: viewModel.currentPage)?.chapter { expanded.insert(chapter) }
    }

    private func row(_ entry: OutlineEntry, hasSections: Bool) -> some View {
        let isCurrent = entry.id == current
        let isChapter = entry.id == entry.chapter
        let isOpen = expanded.contains(entry.id)
        return HStack(spacing: 0) {
            Button {
                AppHaptics.light()
                onSelect(entry.page)
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Text(entry.title)
                        .font(isChapter ? AppFonts.documentTitle : AppFonts.subheadline)
                        .fontWeight(isCurrent ? .semibold : nil)
                        .foregroundColor(isCurrent ? AppColors.accentText : AppColors.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                        .padding(.leading, CGFloat(min(entry.depth, 4)) * AppSpacing.md)
                    Spacer(minLength: 0)
                    Text(entry.page.formatted())
                        .font(AppFonts.subheadline.monospacedDigit())
                        .foregroundColor(isCurrent ? AppColors.accentText : AppColors.inkSecondary)
                }
                .padding(.leading, AppSpacing.lg)
                .padding(.trailing, hasSections ? 0 : AppSpacing.md)
                .padding(.vertical, AppSpacing.xs)
                .frame(minHeight: AppSpacing.iconButtonSize)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            if hasSections {
                Button {
                    withAnimation(AppAnimations.easeFast) { expanded.formSymmetricDifference([entry.id]) }
                } label: {
                    Image(systemName: AppImages.chevronRight)
                        .font(AppFonts.metadata.weight(.semibold))
                        .foregroundColor(AppColors.inkSecondary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                        .frame(width: 36, height: AppSpacing.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isOpen ? AppStrings.Viewer.collapse : AppStrings.Viewer.expand)
            }
        }
        .background {
            if isCurrent { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(AppColors.accentSoft) }
        }
        .overlay(alignment: .leading) {
            if isCurrent {
                RibbonShape(notch: 4).fill(AppColors.ribbon).frame(width: 8, height: 20).padding(.leading, AppSpacing.xxs)
            }
        }
    }
}

// MARK: - Pages

private struct PagesGrid: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    /// Nil fits as many as there is room for.
    let columns: Int?
    let onSelect: (Int) -> Void

    @State private var thumbnails = PageThumbnails()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: columns.map { Array(repeating: GridItem(.flexible(), spacing: AppSpacing.md), count: $0) }
                            ?? [GridItem(.adaptive(minimum: 96), spacing: AppSpacing.md)],
                          spacing: AppSpacing.md) {
                    ForEach(1 ... max(1, viewModel.pageCount), id: \.self) { page in
                        cell(page).id(page)
                    }
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, AppSpacing.xs)
            }
            .onAppear {
                thumbnails.url = viewModel.currentPDF
                DispatchQueue.main.async { proxy.scrollTo(viewModel.currentPage, anchor: .center) }
            }
            .onChange(of: viewModel.currentPage) {
                // Only the strip next to the page follows along. In the sheet you are browsing.
                if columns != nil { withAnimation { proxy.scrollTo(viewModel.currentPage) } }
            }
        }
    }

    private func cell(_ page: Int) -> some View {
        let isCurrent = page == viewModel.currentPage
        return Button {
            AppHaptics.light()
            onSelect(page)
        } label: {
            VStack(spacing: AppSpacing.xxs) {
                PageThumbnail(page: page, thumbnails: thumbnails)
                    .overlay {
                        RoundedRectangle(cornerRadius: AppSpacing.radiusCover, style: .continuous)
                            .stroke(isCurrent ? AppColors.accentText : AppColors.separator.opacity(0.4), lineWidth: isCurrent ? 2.5 : 0.5)
                    }
                Text(page.formatted())
                    .font(AppFonts.metadata.monospacedDigit())
                    .fontWeight(isCurrent ? .bold : nil)
                    .foregroundColor(isCurrent ? AppColors.ink : AppColors.inkSecondary)
            }
        }
        .buttonStyle(AppPressableStyle())
        .accessibilityLabel(AppStrings.AI.pageLabel(page))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

private struct PageThumbnail: View {
    let page: Int
    let thumbnails: PageThumbnails
    @State private var image: UIImage?

    var body: some View {
        AppColors.fill
            .aspectRatio(AppSpacing.coverAspectRatio, contentMode: .fit)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipShape(RoundedRectangle(cornerRadius: AppSpacing.radiusCover, style: .continuous))
            .task {
                // Pages that only fly by are not worth drawing.
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled else { return }
                image = await thumbnails.image(page)
            }
    }
}

/// Draws page pictures away from the main thread, from its own copy of the document.
private final class PageThumbnails {
    var url: URL?
    private var document: PDFDocument?
    private let images = NSCache<NSNumber, UIImage>()
    private let queue = DispatchQueue(label: "reader.thumbnails", qos: .userInitiated)

    init() { images.countLimit = 200 }

    func image(_ page: Int) async -> UIImage? {
        if let known = images.object(forKey: page as NSNumber) { return known }
        return await withCheckedContinuation { continuation in
            queue.async { [self] in
                if document == nil { document = url.flatMap(PDFDocument.init) }
                let image = document?.page(at: page - 1).flatMap { ThumbnailStore.draw($0, pixelWidth: 300) }
                if let image { images.setObject(image, forKey: page as NSNumber) }
                continuation.resume(returning: image)
            }
        }
    }
}

// MARK: - Go to page

struct GoToPageBar: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    var startsFocused = false
    let onDone: () -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var page: Int? {
        guard let page = Int(text), page >= 1, page <= viewModel.pageCount else { return nil }
        return page
    }

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Text(AppStrings.Viewer.goToPage)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.ink)
            TextField("", text: $text, prompt: Text(viewModel.currentPage, format: .number.grouping(.never)))
                .font(AppFonts.documentTitle.monospacedDigit())
                .foregroundColor(AppColors.ink)
                .multilineTextAlignment(.center)
                .keyboardType(.numberPad)
                .focused($isFocused)
                .onSubmit(go)
                .frame(width: 58)
                .frame(minHeight: 34)
                .background(AppColors.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityLabel(AppStrings.Viewer.goToPage)
            Text(AppStrings.Viewer.ofCount(viewModel.pageCount))
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Button(action: go) {
                Text(AppStrings.Viewer.go)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(page == nil ? AppColors.inkSecondary : AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.md)
                    .frame(minHeight: 40)
                    .background(page == nil ? AppColors.fill : AppColors.accent, in: Capsule())
            }
            .buttonStyle(AppPressableStyle())
            .disabled(page == nil)
        }
        .padding(.leading, AppSpacing.md)
        .padding(.trailing, 5)
        .frame(minHeight: AppSpacing.barHeight)
        .onAppear { if startsFocused { isFocused = true } }
    }

    private func go() {
        guard let page else { return }
        AppHaptics.light()
        viewModel.jumpToPage(page)
        onDone()
    }
}
