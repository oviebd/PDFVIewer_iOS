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

    init(pdfFile: PDFModelData) {
        let store = try? PDFLocalDataStore()
        let repo = PDFLocalRepositoryImpl(store: store!)

        _viewModel = StateObject(wrappedValue: PDFViewerViewModel(pdfFile: pdfFile, repository: repo))
    }

    var body: some View {
        ZStack {
            AppColors.surfaceSecondary.ignoresSafeArea()

            VStack(spacing: 0) {
                pdfContent
            }

            readingOverlay

            overlayControls

            Color.black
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
        .animation(.easeInOut(duration: 0.3), value: viewModel.showControls)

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

        .navigationBarHidden(true)

        .sheet(isPresented: $viewModel.showBrightnessControls) {
            brightnessSettingsSheet
        }
        .sheet(isPresented: $viewModel.showAIAssistant) {
            AIAssistantSheet { route in
                viewModel.openAIRoute(route)
            }
        }
        .sheet(isPresented: $viewModel.showExplainSheet) {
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
        }
        .sheet(item: $viewModel.activeAIRoute) { route in
            aiFeatureSheet(for: route)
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
                .ignoresSafeArea()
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
                    .transition(.move(edge: .top).combined(with: .opacity))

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
    }

    var topBarOverlay: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: { dismiss() }) {
                    Image(systemName: AppImages.back)
                        .font(AppFonts.iconMedium)
                        .foregroundColor(AppColors.primary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)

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
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, AppSpacing.xxxl)

                Spacer()

                HStack(spacing: AppSpacing.xs) {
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
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xs)
            .background(
                AppColors.surface
                    .ignoresSafeArea(edges: .top)
            )
            .overlay(alignment: .bottom) {
                Divider()
            }
        }
    }

    private func topBarIconButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(AppFonts.iconMedium)
                .foregroundColor(AppColors.textPrimary)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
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
        .presentationDetents([.height(250)])
        .presentationDragIndicator(.visible)
    }
}
