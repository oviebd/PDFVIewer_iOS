//
//  AppSegments.swift
//  PDFViewer
//
//  Two or three choices side by side, and the header every panel shares.
//

import SwiftUI

struct AppSegments<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    /// White on a light track. A dark track needs a color to stand out.
    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    AppHaptics.selection()
                    withAnimation(reduceMotion ? nil : AppAnimations.quickSpring) { selection = option.value }
                } label: {
                    Text(option.title)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(isSelected ? (isDark ? AppColors.onPrimary : AppColors.ink) : AppColors.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppSpacing.xs)
                        .padding(.vertical, AppSpacing.xxs)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(isDark ? AppColors.accent : AppColors.surface)
                                    .shadow(color: .black.opacity(isDark ? 0 : 0.1), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(AppColors.fill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct PanelHeader: View {
    let title: String
    var onClose: (() -> Void)?

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            Text(title)
                .font(AppFonts.modalTitle)
                .foregroundColor(AppColors.ink)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: AppImages.close)
                        .font(AppFonts.iconSmall)
                        .foregroundColor(AppColors.inkSecondary)
                        .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityLabel(AppStrings.Navigation.close)
            }
        }
        .padding(.trailing, onClose == nil ? 0 : -AppSpacing.sm)
        .frame(minHeight: AppSpacing.iconButtonSize)
    }
}

extension View {
    /// A sheet exactly as tall as its content, also with large text.
    func fittedSheet(background: Color = AppColors.ground) -> some View {
        modifier(FittedSheet(background: background))
    }
}

private struct FittedSheet: ViewModifier {
    let background: Color
    @State private var height: CGFloat = 320

    func body(content: Content) -> some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(background)
    }
}
