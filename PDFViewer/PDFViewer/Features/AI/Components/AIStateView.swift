//
//  AIStateView.swift
//  PDFViewer
//

import SwiftUI

struct AIStateView: View {
    let message: String

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            ProgressView()
                .tint(AppColors.primary)
            Text(message)
                .subheadlineStyle()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.md)
        .appCardStyle(cornerRadius: AppSpacing.cornerRadiusMD)
    }
}

struct AIErrorView: View {
    let message: String
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(AppColors.warning)
                Text(message)
                    .subheadlineStyle()
            }

            if let onRetry {
                AppSecondaryButton(title: AppStrings.AI.tryAgain, isFullWidth: false, action: onRetry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.md)
        .background(AppColors.destructiveMuted)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
    }
}

struct AISourcePagesView: View {
    let pages: [Int]
    let onSelectPage: (Int) -> Void

    var body: some View {
        if !pages.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(AppStrings.AI.sources)
                    .sectionHeaderStyle()

                FlowLayout(spacing: AppSpacing.xs) {
                    ForEach(pages, id: \.self) { page in
                        Button {
                            AppHaptics.light()
                            onSelectPage(page)
                        } label: {
                            Text(AppStrings.AI.pageLabel(page))
                                .font(AppFonts.caption)
                                .foregroundColor(AppColors.primary)
                                .padding(.horizontal, AppSpacing.sm)
                                .padding(.vertical, AppSpacing.xxs)
                                .background(AppColors.brandSurface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(AppPressableStyle())
                    }
                }
            }
        }
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: proposal, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var frames: [CGRect] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), frames)
    }
}
