//
//  PDFAnnotationView.swift
//  PDFViewer
//
//  Created by Antigravity on 12/2/26.
//

import SwiftUI

struct PDFAnnotationView: View {
    @ObservedObject var viewModel: AnnotationViewModel
    @EnvironmentObject var drawingToolManager: DrawingToolManager
    var showControls: Bool

    var body: some View {
        ZStack {
            if showControls {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    bottomAnnotationBar
                }
                .padding(.bottom, AppSpacing.xs)
            }

            if viewModel.isExportingPDF {
                ZStack {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()

                    VStack(spacing: AppSpacing.md) {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)

                        Text("Saving PDF...")
                            .font(AppFonts.headline)
                            .foregroundColor(.white)
                    }
                    .padding(AppSpacing.xl)
                    .background(AppColors.surface)
                    .cornerRadius(AppSpacing.cornerRadiusLG)
                }
                .zIndex(300)
            }
        }
        .sheet(isPresented: $viewModel.showPalette) {
            annotationSettingsSheet
        }
        .overlay {
            if viewModel.showSaveSuccess {
                ZStack {
                    Color.black.opacity(0.4)
                        .ignoresSafeArea()
                        .onTapGesture {
                            viewModel.showSaveSuccess = false
                        }

                    SaveSuccessModalView(
                        fileName: viewModel.successFileName,
                        fileLocation: viewModel.successFileLocation,
                        onOpenLocation: {
                            viewModel.openSavedLocation()
                            viewModel.showSaveSuccess = false
                        },
                        onShare: {
                            viewModel.showSaveSuccess = false
                            viewModel.showShareSheet = true
                        },
                        onClose: {
                            viewModel.showSaveSuccess = false
                            viewModel.shareURL = nil
                            viewModel.showShareSheet = false
                        }
                    )
                    .transition(.scale.combined(with: .opacity))
                }
                .zIndex(200)
            }
        }
        .animation(.spring(), value: viewModel.showSaveSuccess)
        .sheet(isPresented: $viewModel.showShareSheet) {
            if let url = viewModel.shareURL {
                ActivityView(activityItems: [url])
            }
        }
    }

    private var isColorPickerInactive: Bool {
        viewModel.annotationSettingData.annotationTool == .none
            || viewModel.annotationSettingData.annotationTool == .eraser
    }

    var bottomAnnotationBar: some View {
        AnnotationBottomBar {
            ToolbarSegment(horizontalPadding: AppSpacing.md) {
                ToolbarIconButton(
                    systemName: AppImages.undo,
                    color: viewModel.canUndo ? AppColors.primary : AppColors.disabledToolColor,
                    isEnabled: viewModel.canUndo || !SubscriptionManager.shared.isAnnotationHistoryAllowed,
                    action: viewModel.undo
                )

                ToolbarIconButton(
                    systemName: AppImages.redo,
                    color: viewModel.canRedo ? AppColors.primary : AppColors.disabledToolColor,
                    isEnabled: viewModel.canRedo || !SubscriptionManager.shared.isAnnotationHistoryAllowed,
                    action: viewModel.redo
                )
            }

            ToolbarSegment {
                AnnotationListControllerView(
                    annotationSettingItems: drawingToolManager.pdfSettings,
                    onDrawingToolSelected: {
                        viewModel.selectTool($0, manager: drawingToolManager)
                    },
                    onPalettePressed: { _ in }
                )
            }

            ToolbarSegment(horizontalPadding: AppSpacing.xs) {
                colorPickerButton
            }
        }
        .padding(.bottom, AppSpacing.sm)
    }

    private var colorPickerButton: some View {
        Button {
            if !isColorPickerInactive {
                viewModel.showPalette = true
            }
        } label: {
            Circle()
                .fill(
                    isColorPickerInactive
                        ? Color(viewModel.lastDrawingColor)
                        : Color(viewModel.annotationSettingData.color)
                )
                .frame(
                    width: AppSpacing.colorIndicatorMedium,
                    height: AppSpacing.colorIndicatorMedium
                )
                .overlay(
                    Circle()
                        .stroke(AppColors.onPrimary, lineWidth: AppSpacing.circleStroke)
                )
                .frame(
                    width: AnnotationToolbarLayout.buttonSize,
                    height: AnnotationToolbarLayout.buttonSize,
                    alignment: .center
                )
                .opacity(isColorPickerInactive ? 0.6 : 1.0)
        }
        .frame(
            width: AnnotationToolbarLayout.buttonSize,
            height: AnnotationToolbarLayout.buttonSize,
            alignment: .center
        )
        .contentShape(Rectangle())
        .buttonStyle(.plain)
        .disabled(isColorPickerInactive)
    }

    var annotationSettingsSheet: some View {
        AnnotationSettingsView(
            showPalette: $viewModel.showPalette,
            annotationSetting: $viewModel.annotationSettingData,
            onDataChanged: {
                viewModel.updateAnnotationData(viewModel.annotationSettingData, manager: drawingToolManager)
            }
        )
        .presentationDetents([.height(250)])
        .presentationDragIndicator(.visible)
    }
}
