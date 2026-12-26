//
//  PDFViewerView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 25/3/25.
//

import SwiftUI

struct PDFViewerView: View {
    @StateObject private var viewModel: PDFViewerViewModel
    @StateObject private var subscriptionVM = SubscriptionPlanViewModel()
    let onClose: () -> Void

    init(pdfFile: PDFModelData, onClose: @escaping () -> Void = {}) {
        _viewModel = StateObject(wrappedValue: PDFViewerViewModel(pdfFile: pdfFile, repository: PDFLocalRepositoryImpl(store: .shared)))
        self.onClose = onClose
    }

    var body: some View {
        ReaderScreen(viewModel: viewModel, onClose: close)
            .onAppear {
                viewModel.updateLastOpenedtime()
                viewModel.startTrackingProgress()
                viewModel.goToPage()
                viewModel.startReadingText()
                viewModel.annotationViewModel.onPremiumRestricted = { subscriptionVM.explain(.export) }
            }
            .task { await viewModel.loadOutline() }
            .onDisappear { viewModel.unloadPdfData() }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                viewModel.saveAnnotations()
            }
            .alert(subscriptionVM.premiumAlertTitle, isPresented: $subscriptionVM.isShowingPremiumAlert) {
                Button(AppStrings.Premium.see) { subscriptionVM.isShowingPaywall = true }
                Button(AppStrings.Premium.notNow, role: .cancel) {}
            } message: {
                Text(subscriptionVM.premiumAlertMessage)
            }
            .sheet(isPresented: $subscriptionVM.isShowingPaywall) { PaywallPage() }
    }

    /// The library shows the page as soon as it is back, before this view has disappeared.
    private func close() {
        viewModel.saveLastOpenedPageNumberInDb()
        onClose()
    }
}

/// The page with its controls. iPhone and iPad share the page view, so it survives resizing.
private struct ReaderScreen: View {
    @EnvironmentObject private var theme: AppTheme
    @EnvironmentObject private var tools: DrawingToolManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn
    @Environment(\.preferredPencilDoubleTapAction) private var pencilDoubleTap
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ObservedObject var viewModel: PDFViewerViewModel
    @ObservedObject private var markup: AnnotationViewModel
    @StateObject private var search: SearchViewModel
    @StateObject private var ask: AskViewModel
    @State private var isSidebarOpen = false
    @State private var askHeight = PresentationDetent.medium
    @State private var width: CGFloat = 0
    let onClose: () -> Void

    init(viewModel: PDFViewerViewModel, onClose: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onClose = onClose
        markup = viewModel.annotationViewModel
        _search = StateObject(wrappedValue: SearchViewModel(document: viewModel.text, url: viewModel.currentPDF))
        _ask = StateObject(wrappedValue: AskViewModel(document: viewModel.text))
    }

    /// The iPad toolbar needs room. Narrow windows get the iPhone controls.
    private var isPad: Bool {
        DeviceLayout.isPad(horizontalSizeClass, verticalSizeClass) && width >= 760
    }

    private var showsControls: Bool {
        viewModel.showControls || isVoiceOverOn || markup.tool != .none
    }

    private var animation: Animation? { reduceMotion ? AppAnimations.easeFast : AppAnimations.smoothSpring }

    var body: some View {
        ZStack {
            Color(viewModel.settings.readingMode.surroundings).ignoresSafeArea()

            HStack(spacing: 0) {
                if isPad, isSidebarOpen {
                    ReaderSidebar(viewModel: viewModel)
                        .padding(.top, PadReaderBar.height)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }

                page

                if isPad, viewModel.isAskDocked {
                    AskView(ask: ask, viewModel: viewModel, onClose: { viewModel.isAskDocked = false })
                        .background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
                        .frame(width: PadReaderBar.askWidth)
                        .padding(.top, PadReaderBar.height)
                        .padding([.trailing, .bottom], AppSpacing.md)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            if isPad {
                PadReaderBar(viewModel: viewModel, markup: markup, tools: tools, search: search,
                             isSidebarOpen: sidebarBinding, onAsk: toggleDockedAsk, onAskAbout: askAbout, onClose: onClose)
                    .opacity(showsControls ? 1 : 0)
                    .allowsHitTesting(showsControls)
                    .accessibilityHidden(!showsControls)
            } else {
                PhoneReaderControls(viewModel: viewModel, markup: markup, tools: tools, isVisible: showsControls, onClose: onClose)
                    .sheet(item: $viewModel.panel, content: phonePanel)
            }

            Color.black.opacity(viewModel.dimming)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            if markup.isExportingPDF { savingCopy }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .animation(animation, value: showsControls)
        .animation(animation, value: markup.tool != .none)
        .animation(animation, value: isSidebarOpen)
        .animation(animation, value: viewModel.isAskDocked)
        .background { shortcuts }
        .statusBarHidden(!showsControls)
        .persistentSystemOverlays(showsControls ? .automatic : .hidden)
        .hiddenNavigationChrome()
        .onAppear {
            viewModel.actions.onExplainRequested = explain
            theme.isReadingAtNight = viewModel.settings.readingMode == .night
        }
        .onChange(of: viewModel.settings.readingMode) { theme.isReadingAtNight = viewModel.settings.readingMode == .night }
        .onDisappear {
            markup.annotationSettingData = .noneData()
            theme.isReadingAtNight = false
            ask.stop()
        }
        .onChange(of: isPad) { moveAskToNewLayout() }
        .onPencilDoubleTap { _ in switchToEraser() }
        .sheet(item: $markup.shareURL) { ActivityView(activityItems: [$0]) }
        .alert(AppStrings.Markup.exportFailedTitle, isPresented: $markup.exportFailed) {
            Button(AppStrings.Navigation.ok) {}
        } message: {
            Text(AppStrings.Markup.exportFailedMessage)
        }
    }

    // MARK: - Page

    @ViewBuilder
    private var page: some View {
        if let url = viewModel.currentPDF {
            PDFKitView(pdfURL: url, settings: viewModel.settings, mode: $markup.annotationSettingData, actions: viewModel.actions,
                       controlInsets: isPad ? UIEdgeInsets(top: PadReaderBar.height, left: 16, bottom: 56, right: 16)
                                            : UIEdgeInsets(top: 60, left: 0, bottom: 104, right: 0))
                // Vertical only: the panels on iPad sit next to the page, not on top of it.
                .ignoresSafeArea(edges: .vertical)
        } else {
            AppEmptyState(icon: AppImages.document, title: AppStrings.Viewer.cannotOpen, subtitle: AppStrings.Confirmation.missingMessage)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var savingCopy: some View {
        HStack(spacing: AppSpacing.sm) {
            ProgressView()
            Text(AppStrings.Markup.saving).font(AppFonts.subheadline).foregroundColor(AppColors.ink)
        }
        .padding(AppSpacing.lg)
        .floatingChrome()
    }

    // MARK: - Panels

    @ViewBuilder
    private func phonePanel(_ panel: ReaderPanel) -> some View {
        switch panel {
        case .contents, .goToPage:
            ContentsPanel(viewModel: viewModel, startsAtPageField: panel == .goToPage) { viewModel.panel = nil }
                .presentationDetents([.fraction(0.85), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(AppColors.ground)
        case .search:
            ReaderSearchView(search: search, viewModel: viewModel, onAsk: askAbout) { viewModel.panel = nil }
                .presentationBackground(AppColors.ground)
        case .appearance:
            AppearancePanel(viewModel: viewModel) { viewModel.panel = nil }
                // A dark panel has to stand out from the dark page behind it.
                .fittedSheet(background: viewModel.settings.readingMode == .night ? AppColors.surface : AppColors.ground)
                .presentationBackgroundInteraction(.enabled) // no dimming, so the page shows its real brightness
        case .ask:
            AskView(ask: ask, viewModel: viewModel, onShowPage: { askHeight = .medium }, onClose: { viewModel.panel = nil })
                .presentationDetents([.medium, .large], selection: $askHeight)
                // Half the screen has no room for answers in very large text.
                .onAppear { if dynamicTypeSize.isAccessibilitySize { askHeight = .large } }
                .presentationDragIndicator(.visible)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationBackground(AppColors.ground)
        }
    }

    /// Next to the page there is only room for both panels on a wide screen.
    private var fitsBothPanels: Bool { width >= 1150 }

    private var sidebarBinding: Binding<Bool> {
        Binding(get: { isSidebarOpen }, set: { isOpen in
            isSidebarOpen = isOpen
            if isOpen, !fitsBothPanels { viewModel.isAskDocked = false }
        })
    }

    private func toggleDockedAsk() { viewModel.isAskDocked ? (viewModel.isAskDocked = false) : openAsk() }

    private func openAsk() {
        if isPad {
            viewModel.panel = nil
            viewModel.isAskDocked = true
            if !fitsBothPanels { isSidebarOpen = false }
        } else {
            viewModel.panel = .ask
        }
    }

    private func explain(_ text: String, page: Int) {
        openAsk()
        ask.explain(text, page: page)
    }

    private func askAbout(_ text: String) {
        openAsk()
        ask.input = text
    }

    private func moveAskToNewLayout() {
        if isPad, viewModel.panel == .ask {
            openAsk()
        } else if !isPad, viewModel.isAskDocked {
            viewModel.isAskDocked = false
            viewModel.panel = .ask
        }
    }

    // MARK: - Keyboard and Pencil

    private func switchToEraser() {
        guard markup.tool != .none, pencilDoubleTap != .ignore else { return }
        markup.select(markup.tool == .eraser ? tools.lastTool : .eraser, in: tools)
    }

    /// Zooming has no buttons on screen: you pinch. These are for the keyboard and VoiceOver.
    private var shortcuts: some View {
        Group {
            Button(AppStrings.Viewer.zoomIn, action: viewModel.zoomIn).keyboardShortcut("+")
            Button(AppStrings.Viewer.zoomIn, action: viewModel.zoomIn).keyboardShortcut("=").accessibilityHidden(true)
            Button(AppStrings.Viewer.zoomOut, action: viewModel.zoomOut).keyboardShortcut("-")
            Button(AppStrings.Viewer.search) { viewModel.panel = .search }.keyboardShortcut("f").accessibilityHidden(true)
            Button(AppStrings.Viewer.back, action: onClose).keyboardShortcut("w").accessibilityHidden(true)
            Button(AppStrings.Viewer.previousPage) { viewModel.actions.turnPage(by: -1) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button(AppStrings.Viewer.nextPage) { viewModel.actions.turnPage(by: 1) }.keyboardShortcut(.rightArrow, modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
    }
}

#Preview {
    PDFViewerView(pdfFile: samplePDFModelData)
        .environmentObject(AppTheme.shared)
        .environmentObject(DrawingToolManager.dummyData())
}
