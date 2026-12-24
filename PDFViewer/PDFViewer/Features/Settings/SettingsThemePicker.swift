//
//  SettingsThemePicker.swift
//  PDFViewer
//
//  System, Light and Dark, each shown as a small screen.
//

import SwiftUI

struct SettingsThemePicker: View {
    @Binding var selection: ThemePreference

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.sm) {
            ForEach(ThemePreference.allCases) { preference in
                let isSelected = selection == preference
                Button {
                    AppHaptics.selection()
                    selection = preference
                } label: {
                    VStack(spacing: AppSpacing.xs) {
                        ThemePreview(preference: preference)
                            .frame(height: 68)
                            .clipShape(shape)
                            .overlay(shape.stroke(isSelected ? AppColors.accentText : AppColors.separator, lineWidth: isSelected ? 2.5 : 1))
                        Text(preference.displayName)
                            .font(AppFonts.footnote)
                            .fontWeight(isSelected ? .semibold : nil)
                            .foregroundColor(AppColors.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityElement()
                .accessibilityLabel(preference.displayName)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }
}

private struct ThemePreview: View {
    let preference: ThemePreference

    var body: some View {
        switch preference {
        case .light: screen(.light)
        case .dark: screen(.dark)
        case .system:
            screen(.light).overlay {
                screen(.dark).mask {
                    HStack(spacing: 0) { Color.clear; Color.black }
                }
            }
        }
    }

    private func screen(_ scheme: ColorScheme) -> some View {
        AppColors.ground
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([0.62, 0.8, 0.45], id: \.self) { width in
                        Capsule()
                            .fill(AppColors.inkSecondary.opacity(0.55))
                            .frame(height: 6)
                            .containerRelativeWidth(width)
                    }
                }
                .padding(.horizontal, 14)
            }
            .environment(\.colorScheme, scheme)
    }
}

private extension View {
    func containerRelativeWidth(_ fraction: CGFloat) -> some View {
        frame(maxWidth: .infinity, alignment: .leading).scaleEffect(x: fraction, anchor: .leading)
    }
}

#Preview {
    SettingsThemePicker(selection: .constant(.system)).padding().background(AppColors.surface)
}
