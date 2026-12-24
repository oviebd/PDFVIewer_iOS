//
//  PDFViewerView.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 25/3/25.
//

import Combine
import PDFKit
import SwiftUI

struct PDFViewerView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var drawingToolManager: DrawingToolManager
    @StateObject private var viewModel: PDFViewerViewModel
    @StateObject private var subscriptionVM = SubscriptionPlanViewModel()
    @State private var windowTopInset: CGFloat = WindowTopSafeAreaReader.currentTopInset
    let showsBackButton: Bool

    init(pdfFile: PDFModelData, showsBackButton: Bool = true) {
        let repo = PDFLocalRepositoryImpl(store: .shared)

        _viewModel = StateObject(wrappedValue: PDFViewerViewModel(pdfFile: pdfFile, repository: repo))
        self.showsBackButton = showsBackButton
    }

    var body: some View {
        ZStack {
            AppColors.surfaceSecondary.ignoresSafeArea()

            VStack(spacing: 0) {
                pdfContent
            }

            readingOverlay

            overlayControls

            AppColors.scrim
                .opacity(viewModel.getBrightnessOpacity())
                .edgesIgnoringSafeArea(.all)
                .allowsHitTesting(false)

            PDFAnnotationView(viewModel: viewModel.annotationViewModel, showControls: viewModel.showControls)
                .zIndex(200)

            if viewModel.showGoToPageDialog {
                GoToPageDialog(
                    isPresented: $viewModel.showGoToPageDialog,
                    totalPages: viewModel.getTotalPages(),
                    onGo: { page in
                        viewModel.jumpToPage(page)
                    }
                )
                .zIndex(300)
            }

            // pageProgressText
        }
        .animation(AppAnimations.easeNormal, value: viewModel.showControls)
        .background {
            WindowTopSafeAreaReader { top in
                if windowTopInset != top {
                    windowTopInset = top
                }
            }
        }
        .onAppear {
            viewModel.updateLastOpenedtime()
            viewModel.startTrackingProgress()
            viewModel.goToPage()
            viewModel.startDocumentIndexing()
            
            viewModel.annotationViewModel.onPremiumRestricted = { message in
                subscriptionVM.showPremiumAlert(message: message)
            }
        }
        .onDisappear {
            viewModel.unloadPdfData()
            drawingToolManager.selectePdfdSetting = .noneData()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            viewModel.saveAnnotations()
        }
        .hiddenNavigationChrome()

        .adaptiveSheet(isPresented: $viewModel.showBrightnessControls) {
            brightnessSettingsSheet
        }
        .adaptiveSheet(isPresented: $viewModel.showAIAssistant) {
            AIAssistantSheet { route in
                viewModel.showAIAssistant = false
                viewModel.openAIRoute(route)
            }
        }
        .adaptiveSheet(isPresented: $viewModel.showExplainSheet) {
            ExplainView(
                selectedText: viewModel.explainSelectionText,
                pageNumber: viewModel.explainPageNumber,
                documentURL: viewModel.currentPDF,
                onAskAboutThis: {
                    viewModel.showExplainSheet = false
                    viewModel.openAIRoute(.chat)
                },
                onNavigateToPage: { page in
                    viewModel.showExplainSheet = false
                    viewModel.navigateToPage(page)
                }
            )
            .adaptiveFeatureSheetDetents()
        }
        .adaptiveSheet(item: $viewModel.activeAIRoute) { route in
            aiFeatureSheet(for: route)
                .adaptiveFeatureSheetDetents()
        }
        .premiumFeatureAlert(
            isPresented: $subscriptionVM.isShowingPremiumAlert,
            title: subscriptionVM.premiumAlertTitle,
            message: subscriptionVM.premiumAlertMessage
        ) {
            subscriptionVM.isShowingPaywall = true
        }
        .fullScreenCover(isPresented: $subscriptionVM.isShowingPaywall) {
            PlanPage()
        }
    }
}

#Preview {
    NavigationStack {
        PDFViewerView(pdfFile: samplePDFModelData)
            .environmentObject(DrawingToolManager.dummyData())
    }
}

extension PDFViewerView {
    var pdfContent: some View {
        Group {
            if let currentPDFURL = viewModel.currentPDF {
                PDFKitView(
                    pdfURL: currentPDFURL,
                    settings: viewModel.settings,
                    mode: $viewModel.annotationViewModel.annotationSettingData,
                    actions: viewModel.actions
                )
                // Vertical only: on iPad the sidebar is a horizontal safe area and would cover the page.
                .ignoresSafeArea(edges: .vertical)
                .onTapGesture {
                    if viewModel.annotationViewModel.annotationSettingData.annotationTool == .none {
                        withAnimation {
                            viewModel.showControls.toggle()
                        }
                    }
                }
            } else {
                Text(AppStrings.PDFInfo.noData)
            }
        }
    }

    var readingOverlay: some View {
        Group {
            if let overlay = viewModel.readingMode.overlayColor {
                overlay.edgesIgnoringSafeArea(.all).allowsHitTesting(false)
            }
        }
    }

    var overlayControls: some View {
        VStack(spacing: 0) {
            if viewModel.showControls {
                topBarOverlay
                    .transition(AppAnimations.slideFromLeading.combined(with: .opacity))

                Spacer(minLength: 0)
                    .allowsHitTesting(false)

                HStack {
                    Spacer(minLength: 0)
                        .allowsHitTesting(false)
                    floatingButtons
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(viewModel.showControls)
    }
}

extension PDFViewerView {
    var floatingButtons: some View {
        VStack(spacing: AppSpacing.md) {
            ControlButton(systemName: AppImages.zoomOut, action: viewModel.zoomOut)
            ControlButton(systemName: AppImages.zoomIn, action: viewModel.zoomIn)
        }
        .padding(.trailing, AppSpacing.md)
        .padding(.bottom, AnnotationToolbarLayout.reservedBottomHeight)
        .transition(AppAnimations.fadeScale)
    }

    var topBarOverlay: some View {
        HStack {
            if showsBackButton {
                SolidIconButton(
                    systemName: AppImages.back,
                    backgroundColor: AppColors.brandSurface,
                    foregroundColor: AppColors.primary,
                    action: { dismiss() }
                )
            } else {
                Color.clear
                    .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
            }

            Spacer()

            VStack(spacing: AppSpacing.xxs) {
                Text(viewModel.pdfData.title ?? AppStrings.PDFInfo.unknownFile)
                    .font(AppFonts.headline)
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)

                Button {
                    if SubscriptionManager.shared.isGoToPageAllowed {
                        viewModel.showGoToPageDialog = true
                    } else {
                        subscriptionVM.showPremiumAlert(message: subscriptionVM.goToPageRestrictedMessage)
                    }
                } label: {
                    Text(viewModel.pageProgressText)
                        .font(AppFonts.pageProgress)
                        .foregroundColor(AppColors.primary)
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(AppColors.brandSurface)
                        .clipShape(Capsule())
                }
                .buttonStyle(AppPressableStyle())
            }
            .padding(.horizontal, AppSpacing.md)

            Spacer()

            HStack(spacing: AppSpacing.xxs) {
                topBarIconButton(systemName: AppImages.ai) {
                    viewModel.showAIAssistant = true
                }

                topBarIconButton(systemName: AppImages.search) {
                    viewModel.openAIRoute(.search)
                }

                topBarIconButton(systemName: AppImages.download) {
                    viewModel.annotationViewModel.exportPdf()
                }

                topBarIconButton(systemName: AppImages.brightness) {
                    viewModel.showBrightnessControls = true
                }

                Menu {
                    Menu(AppStrings.ReadingMode.title) {
                        Button(AppStrings.ReadingMode.normal) { viewModel.onReadingModeChanged(readingMode: .normal) }
                        Button(AppStrings.ReadingMode.sepia) { viewModel.onReadingModeChanged(readingMode: .sepia) }
                        Button(AppStrings.ReadingMode.night) { viewModel.onReadingModeChanged(readingMode: .night) }
                        Button(AppStrings.ReadingMode.eyeComfort) { viewModel.onReadingModeChanged(readingMode: .eyeComfort) }
                    }
                } label: {
                    Image(systemName: AppImages.more)
                        .font(AppFonts.iconMedium)
                        .foregroundColor(AppColors.textPrimary)
                        .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                }
                .buttonStyle(AppPressableStyle())
            }
        }
        .padding(.horizontal, AppSpacing.sm)
        .frame(height: AppSpacing.toolbarHeight)
        .padding(.top, windowTopInset)
        .background(AppColors.elevatedSurface)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .appShadowLight()
    }

    private func topBarIconButton(systemName: String, action: @escaping () -> Void) -> some View {
        SolidIconButton(
            systemName: systemName,
            size: AppSpacing.iconButtonSize,
            backgroundColor: AppColors.brandSurface,
            action: action
        )
    }
}

extension PDFViewerView {
    var pageProgressText: some View {
        VStack {
            Spacer()
            HStack {
                Button {
                    viewModel.showGoToPageDialog = true
                } label: {
                    Text(viewModel.pageProgressText)
                        .font(AppFonts.pageProgress)
                        .foregroundColor(AppColors.textPrimary)
                        .padding(.horizontal, AppSpacing.xs)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(AppColors.surface)
                        .cornerRadius(AppSpacing.cornerRadiusSM)
                }

                Spacer()
            }
            .padding([.leading, .bottom], AppSpacing.sm)
        }
    }
}

extension PDFViewerView {
    @ViewBuilder
    func aiFeatureSheet(for route: AIFeatureRoute) -> some View {
        switch route {
        case .explain:
            ExplainView(
                selectedText: viewModel.currentSelectedText() ?? viewModel.explainSelectionText,
                pageNumber: viewModel.currentPageNumber(),
                documentURL: viewModel.currentPDF,
                onAskAboutThis: {
                    viewModel.dismissAIRoute()
                    viewModel.openAIRoute(.chat)
                },
                onNavigateToPage: { page in
                    viewModel.dismissAIRoute()
                    viewModel.navigateToPage(page)
                }
            )
        case .chat:
            ChatView(documentID: viewModel.pdfData.key) { page in
                viewModel.dismissAIRoute()
                viewModel.navigateToPage(page)
            }
        case .search:
            DocumentSearchView(
                documentID: viewModel.pdfData.key,
                documentURL: viewModel.currentPDF
            ) { result in
                viewModel.dismissAIRoute()
                viewModel.navigateToPage(result.pageNumber, highlightText: result.highlightText)
            }
        case .summarize:
            SummarizeView(
                documentID: viewModel.pdfData.key,
                documentURL: viewModel.currentPDF,
                currentPage: viewModel.currentPageNumber(),
                selectedText: viewModel.currentSelectedText(),
                onAskAboutThis: {
                    viewModel.dismissAIRoute()
                    viewModel.openAIRoute(.chat)
                },
                onNavigateToPage: { page in
                    viewModel.dismissAIRoute()
                    viewModel.navigateToPage(page)
                }
            )
        }
    }

    var brightnessSettingsSheet: some View {
        BrightnessSettingPopupView(showPalette: $viewModel.showBrightnessControls,
                                   value: viewModel.displayBrightness) {
            newValue in
            viewModel.displayBrightness = newValue
        }
        .adaptiveSheetDetents(compactHeight: 250)
    }
}
