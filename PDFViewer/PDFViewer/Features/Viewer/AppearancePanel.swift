//
//  AppearancePanel.swift
//  PDFViewer
//
//  Reading mode, brightness and how pages move.
//

import SwiftUI

struct AppearancePanel: View {
    @ObservedObject var viewModel: PDFViewerViewModel
    var onClose: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            PanelHeader(title: AppStrings.ReadingMode.title, onClose: onClose)
            PageColorPicker(selection: viewModel.settings.readingMode, onSelect: viewModel.setReadingMode)
            VStack(spacing: AppSpacing.xxs) {
                HStack {
                    Text(AppStrings.Viewer.brightness).font(AppFonts.documentTitle).foregroundColor(AppColors.ink)
                    Spacer()
                    Text(brightnessText)
                        .font(AppFonts.subheadline.monospacedDigit())
                        .foregroundColor(AppColors.inkSecondary)
                }
                .accessibilityHidden(true)
                brightness
            }
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(AppStrings.ReadingMode.pageMovement)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(AppColors.ink)
                    .accessibilityAddTraits(.isHeader)
                AppSegments(options: [(false, AppStrings.ReadingMode.scroll), (true, AppStrings.ReadingMode.turnPages)],
                            selection: Binding(get: { viewModel.settings.turnsPages }, set: viewModel.setTurnsPages))
            }
        }
        .padding(AppSpacing.lg)
    }

    private var brightnessText: String {
        Double(viewModel.displayBrightness / 100).formatted(FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0)))
    }

    private var brightness: some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: "sun.min").foregroundColor(AppColors.inkSecondary)
            Slider(value: $viewModel.displayBrightness, in: 20 ... 100)
                .tint(AppColors.accentText)
                .accessibilityLabel(AppStrings.Viewer.brightness)
                .accessibilityValue(brightnessText)
            Image(systemName: "sun.max").foregroundColor(AppColors.ink)
        }
        .font(AppFonts.iconMedium)
    }
}

/// White, Sepia, Comfort and Night. Also used in Settings.
struct PageColorPicker: View {
    let selection: ReadingMode
    let onSelect: (ReadingMode) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            ForEach(ReadingMode.allCases) { mode in
                let isSelected = mode == selection
                Button {
                    AppHaptics.selection()
                    onSelect(mode)
                } label: {
                    VStack(spacing: AppSpacing.xs) {
                        Text(AppStrings.ReadingMode.sample)
                            .font(.title3.bold())
                            .foregroundColor(Color(mode.ink))
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .background(Color(mode.paper), in: shape)
                            .overlay(shape.stroke(isSelected ? AppColors.accentText : AppColors.separator, lineWidth: isSelected ? 2.5 : 0.5))
                        Text(mode.title)
                            .font(AppFonts.footnote)
                            .fontWeight(isSelected ? .semibold : nil)
                            .foregroundColor(AppColors.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityElement()
                .accessibilityLabel(mode.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }
}
