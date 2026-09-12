//
//  AnnotationToolbarLayout.swift
//  PDFViewer
//
//  Fixed-size toolbar segments for consistent icon alignment on all devices.
//

import SwiftUI

enum AnnotationToolbarLayout {
    static let buttonSize: CGFloat = 44
    static let segmentHeight: CGFloat = AppSpacing.toolbarHeight
    static let barVerticalPadding: CGFloat = AppSpacing.xs
    static let reservedBottomHeight: CGFloat = segmentHeight + (barVerticalPadding * 2) + AppSpacing.lg + AppSpacing.sm
}

struct ToolbarIconButton: View {
    let systemName: String
    var font: Font = AppFonts.undoRedo
    var color: Color = AppColors.primary
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(font)
                .foregroundColor(color)
        }
        .frame(
            width: AnnotationToolbarLayout.buttonSize,
            height: AnnotationToolbarLayout.buttonSize,
            alignment: .center
        )
        .contentShape(Rectangle())
        .buttonStyle(AppPressableStyle())
        .disabled(!isEnabled)
    }
}

struct ToolbarSegment<Content: View>: View {
    var horizontalPadding: CGFloat = AppSpacing.sm
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            content()
        }
        .frame(height: AnnotationToolbarLayout.segmentHeight, alignment: .center)
        .padding(.horizontal, horizontalPadding)
        .background(AppColors.surfaceLight)
        .clipShape(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
        )
    }
}

struct AnnotationBottomBar<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.xs) {
            content()
        }
        .fixedSize(horizontal: true, vertical: true)
        .padding(.horizontal, AppSpacing.sm)
        .padding(.vertical, AnnotationToolbarLayout.barVerticalPadding)
        .background(
            Capsule(style: .continuous)
                .fill(AppColors.elevatedSurface)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(AppColors.separator.opacity(0.4), lineWidth: AppSpacing.borderThin)
                )
        )
        .appShadowMedium()
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.horizontal, AppSpacing.md)
    }
}
