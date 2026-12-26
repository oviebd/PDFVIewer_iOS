//
//  ReaderControls.swift
//  PDFViewer
//
//  The floating controls around the page.
//

import SwiftUI

/// One icon inside a floating bar.
struct BarIcon: View {
    let systemName: String
    let label: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            Image(systemName: systemName)
                .font(AppFonts.iconMedium)
                .foregroundColor(isSelected ? AppColors.accentText : AppColors.ink)
                .frame(maxWidth: .infinity)
                .frame(minWidth: AppSpacing.iconButtonSize)
                .frame(height: AppSpacing.iconButtonSize)
                .background { if isSelected { Circle().fill(AppColors.accentSoft) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableStyle())
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .hoverEffect()
    }
}

struct AskButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            Text(AppStrings.Viewer.ask)
                .font(AppFonts.buttonLabel)
                .foregroundColor(AppColors.onPrimary)
                .lineLimit(1)
                .padding(.horizontal, AppSpacing.lg)
                .frame(minHeight: AppSpacing.barHeight)
                .background(AppColors.accent, in: Capsule())
        }
        .buttonStyle(AppPressableStyle())
        .fixedSize()
        .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}

struct UndoRedoButtons: View {
    @ObservedObject var markup: AnnotationViewModel

    var body: some View {
        HStack(spacing: 0) {
            BarIcon(systemName: AppImages.undo, label: AppStrings.Markup.undo, action: markup.undo)
                .keyboardShortcut("z")
                .disabled(!markup.canUndo)
                .opacity(markup.canUndo ? 1 : 0.35)
            BarIcon(systemName: AppImages.redo, label: AppStrings.Markup.redo, action: markup.redo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!markup.canRedo)
                .opacity(markup.canRedo ? 1 : 0.35)
        }
    }
}

// MARK: - iPhone

struct PhoneReaderControls: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager
    let isVisible: Bool
    let onClose: () -> Void

    private let canAsk = AIAvailabilityService().currentStatus().canOfferAsk

    var body: some View {
        VStack(spacing: 0) {
            if isVisible {
                Group {
                    if markup.tool == .none { titleRow } else { markupRow }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
            if isVisible {
                Group {
                    if markup.tool == .none { readingBar } else { MarkupTray(markup: markup, tools: tools) }
                }
                .transition(AppAnimations.slideUp)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.top, AppSpacing.xxs)
        .padding(.bottom, AppSpacing.xs)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var titleRow: some View {
        HStack(spacing: AppSpacing.xs) {
            ControlButton(systemName: AppImages.back, accessibilityLabel: AppStrings.Viewer.back, action: onClose)
            Spacer(minLength: 0)
            Button { viewModel.panel = .goToPage } label: {
                VStack(spacing: 0) {
                    Text(viewModel.pdfData.displayTitle)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(AppColors.ink)
                        .lineLimit(1)
                    Text(viewModel.positionText)
                        .font(AppFonts.metadata.monospacedDigit())
                        .foregroundColor(AppColors.inkSecondary)
                }
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.xxs)
                .frame(minHeight: AppSpacing.iconButtonSize)
                .contentShape(Capsule())
                .floatingChrome()
            }
            .buttonStyle(AppPressableStyle())
            .accessibilityHint(AppStrings.Viewer.goToPage)
            Spacer(minLength: 0)
            Menu {
                Button { viewModel.panel = .goToPage } label: {
                    Label(AppStrings.Viewer.goToPage, systemImage: AppImages.goToPage)
                }
                Picker(selection: Binding(get: { viewModel.settings.readingMode }, set: viewModel.setReadingMode)) {
                    ForEach(ReadingMode.allCases) { Text($0.title).tag($0) }
                } label: {
                    Label(AppStrings.ReadingMode.title, systemImage: AppImages.readingMode)
                }
                .pickerStyle(.menu)
                Button(action: markup.exportPdf) {
                    Label(AppStrings.Viewer.share, systemImage: AppImages.share)
                }
            } label: {
                Image(systemName: AppImages.menuDots)
                    .font(AppFonts.iconMedium)
                    .foregroundColor(AppColors.ink)
                    .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                    .contentShape(Circle())
                    .floatingChrome(in: Circle())
            }
            .accessibilityLabel(AppStrings.Viewer.more)
        }
    }

    private var markupRow: some View {
        HStack {
            Button(action: markup.finish) {
                Text(AppStrings.Navigation.done)
                    .font(AppFonts.buttonLabel)
                    .foregroundColor(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.lg)
                    .frame(minHeight: AppSpacing.iconButtonSize)
                    .background(AppColors.accent, in: Capsule())
            }
            .buttonStyle(AppPressableStyle())
            Spacer()
            UndoRedoButtons(markup: markup)
                .fixedSize()
                .padding(.horizontal, AppSpacing.xxs)
                .floatingChrome()
        }
    }

    private var readingBar: some View {
        VStack(spacing: AppSpacing.xs) {
            if viewModel.pageCount > 1 {
                PageScrubber(viewModel: viewModel)
                    .padding(.horizontal, AppSpacing.sm)
                    .floatingChrome()
            }
            HStack(spacing: AppSpacing.xs) {
                HStack(spacing: 0) {
                    BarIcon(systemName: AppImages.listBullet, label: AppStrings.Viewer.contents) { viewModel.panel = .contents }
                    BarIcon(systemName: AppImages.search, label: AppStrings.Viewer.search) { viewModel.panel = .search }
                    BarIcon(systemName: AppImages.readingMode, label: AppStrings.ReadingMode.open) { viewModel.panel = .appearance }
                    BarIcon(systemName: AppImages.markup, label: AppStrings.Markup.title) { markup.select(tools.lastTool, in: tools) }
                }
                .padding(.horizontal, AppSpacing.xs)
                .frame(minHeight: AppSpacing.barHeight)
                .floatingChrome()

                if canAsk { AskButton { viewModel.panel = .ask } }
            }
        }
    }
}

// MARK: - iPad

struct PadReaderBar: View {
    static let height: CGFloat = 78
    /// The panel next to the page.
    static let askWidth: CGFloat = 320

    @ObservedObject var viewModel: PDFViewerViewModel
    @ObservedObject var markup: AnnotationViewModel
    @ObservedObject var tools: DrawingToolManager
    @ObservedObject var search: SearchViewModel
    @Binding var isSidebarOpen: Bool
    let onAsk: () -> Void
    let onAskAbout: (String) -> Void
    let onClose: () -> Void

    private let canAsk = AIAvailabilityService().currentStatus().canOfferAsk

    var body: some View {
        VStack(spacing: 0) {
            // The tools stay in the middle as long as there is room.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.md) {
                    leading.frame(minWidth: 300, maxWidth: .infinity, alignment: .leading)
                    MarkupToolbar(markup: markup, tools: tools)
                    trailing.frame(minWidth: 300, maxWidth: .infinity, alignment: .trailing)
                }
                HStack(spacing: AppSpacing.xs) {
                    leading.frame(maxWidth: .infinity, alignment: .leading)
                    MarkupToolbar(markup: markup, tools: tools)
                    trailing
                }
            }
            .frame(height: PadReaderBar.height - AppSpacing.sm)
            Spacer(minLength: 0)
            if !isSidebarOpen {
                PageScrubber(viewModel: viewModel)
                    .frame(maxWidth: 480)
                    .padding(.horizontal, AppSpacing.sm)
                    .floatingChrome()
                    .padding(.bottom, AppSpacing.xs)
                    .padding(.trailing, viewModel.isAskDocked ? Self.askWidth + AppSpacing.md : 0)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var leading: some View {
        HStack(spacing: AppSpacing.xs) {
            ControlButton(systemName: AppImages.back, accessibilityLabel: AppStrings.Viewer.back, action: onClose)
            BarIcon(systemName: AppImages.sidebar, label: isSidebarOpen ? AppStrings.Viewer.hideContents : AppStrings.Viewer.showContents,
                    isSelected: isSidebarOpen) { isSidebarOpen.toggle() }
                .fixedSize()
                .floatingChrome(in: Circle())
            Button { viewModel.panel = .goToPage } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(viewModel.pdfData.displayTitle)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(AppColors.ink)
                        .lineLimit(1)
                    Text(viewModel.positionText)
                        .font(AppFonts.metadata.monospacedDigit())
                        .foregroundColor(AppColors.inkSecondary)
                        .fixedSize()
                }
                .padding(.horizontal, AppSpacing.sm)
                .frame(minHeight: AppSpacing.iconButtonSize)
                .contentShape(Capsule())
                .floatingChrome()
            }
            .buttonStyle(AppPressableStyle())
            .accessibilityHint(AppStrings.Viewer.goToPage)
            .popover(isPresented: isShowing(.goToPage)) {
                GoToPageBar(viewModel: viewModel, startsFocused: true) { viewModel.panel = nil }
                    .padding(AppSpacing.md)
                    .frame(width: 340)
            }
        }
    }

    private var trailing: some View {
        HStack(spacing: AppSpacing.xs) {
            HStack(spacing: 0) {
                BarIcon(systemName: AppImages.search, label: AppStrings.Viewer.search, isSelected: viewModel.panel == .search) {
                    viewModel.panel = .search
                }
                .popover(isPresented: isShowing(.search)) {
                    ReaderSearchView(search: search, viewModel: viewModel, onAsk: onAskAbout) { viewModel.panel = nil }
                        .frame(width: 400, height: 560)
                        .background(AppColors.ground.ignoresSafeArea())
                }
                BarIcon(systemName: AppImages.readingMode, label: AppStrings.ReadingMode.open, isSelected: viewModel.panel == .appearance) {
                    viewModel.panel = .appearance
                }
                .popover(isPresented: isShowing(.appearance)) {
                    AppearancePanel(viewModel: viewModel, onClose: nil)
                        .frame(width: 340)
                        .background(AppColors.ground.ignoresSafeArea())
                }
                BarIcon(systemName: AppImages.share, label: AppStrings.Viewer.share, action: markup.exportPdf)
            }
            .fixedSize()
            .padding(.horizontal, AppSpacing.xxs)
            .floatingChrome()

            if canAsk { AskButton(action: onAsk).keyboardShortcut("k") }
        }
    }

    private func isShowing(_ panel: ReaderPanel) -> Binding<Bool> {
        Binding(get: { viewModel.panel == panel }, set: { isShown in
            if !isShown, viewModel.panel == panel { viewModel.panel = nil }
        })
    }
}

// MARK: - Page scrubber

/// The whole document as a line, with the ribbon at your place. Drag it to move.
struct PageScrubber: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    @State private var draggedPage: Int?
    @State private var width: CGFloat = 1

    static let ribbonWidth: CGFloat = 9

    private var page: Int { draggedPage ?? viewModel.currentPage }

    static func page(at x: CGFloat, width: CGFloat, count: Int) -> Int {
        guard count > 1, width > 0 else { return 1 }
        return 1 + Int((min(max(x / width, 0), 1) * CGFloat(count - 1)).rounded())
    }

    var body: some View {
        if viewModel.pageCount > 1 {
            let position = width * CGFloat(page - 1) / CGFloat(viewModel.pageCount - 1)
            ZStack(alignment: .leading) {
                Capsule().fill(AppColors.inkSecondary.opacity(0.3)).frame(height: 3)
                Capsule().fill(AppColors.ribbon).frame(width: max(3, position), height: 3)
                RibbonShape(notch: 5)
                    .fill(AppColors.ribbon)
                    .frame(width: Self.ribbonWidth, height: 19)
                    .scaleEffect(draggedPage == nil ? 1 : 1.25)
                    .offset(x: position - Self.ribbonWidth / 2)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .frame(height: 34)
            .contentShape(Rectangle().inset(by: -5))
            .gesture(drag)
            .padding(.horizontal, AppSpacing.xs)
            .overlay(alignment: .top) { if let draggedPage { bubble(draggedPage) } }
            .animation(AppAnimations.quickSpring, value: draggedPage == nil)
            .accessibilityElement()
            .accessibilityLabel(AppStrings.Viewer.pageScrubber)
            .accessibilityValue(viewModel.positionText)
            .accessibilityAdjustableAction { direction in
                viewModel.actions.turnPage(by: direction == .increment ? 1 : -1)
            }
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let page = Self.page(at: value.location.x, width: width, count: viewModel.pageCount)
                guard page != draggedPage else { return }
                // A tick at each new section, or the finger would buzz all the way.
                if let draggedPage, viewModel.section(forPage: draggedPage)?.id != viewModel.section(forPage: page)?.id {
                    AppHaptics.selection()
                }
                draggedPage = page
            }
            .onEnded { _ in
                if let draggedPage { viewModel.jumpToPage(draggedPage) }
                draggedPage = nil
            }
    }

    private func bubble(_ page: Int) -> some View {
        VStack(spacing: 0) {
            Text(AppStrings.AI.pageLabel(page)).font(AppFonts.pageProgress).foregroundColor(AppColors.ink)
            if let section = viewModel.section(forPage: page) {
                Text(section.title).font(AppFonts.metadata).foregroundColor(AppColors.inkSecondary).lineLimit(1)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.xs)
        .floatingChrome()
        .fixedSize(horizontal: false, vertical: true)
        .offset(y: -52)
        .transition(AppAnimations.fadeScale)
    }
}
