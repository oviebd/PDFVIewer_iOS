//
//  ContinueReadingSection.swift
//  PDFViewer
//
//  The document you read last, with the ones before it beside it on iPad.
//

import SwiftUI

struct ContinueReadingSection: View {
    /// Newest first, never empty.
    let documents: [PDFModelData]
    let isPad: Bool
    let width: CGFloat
    let onOpen: (PDFModelData, CGRect) -> Void

    /// Small cards that fit beside the large one.
    private var smallCardCount: Int {
        guard isPad else { return 0 }
        return width > 800 ? 2 : width > 560 ? 1 : 0
    }

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            card(documents[0]) { ContinueReadingCard(pdf: documents[0], status: documents[0].status) }
                .frame(maxWidth: .infinity)

            ForEach(documents.dropFirst().prefix(smallCardCount), id: \.key) { pdf in
                card(pdf) { RecentCard(pdf: pdf, status: pdf.status) }
                    .frame(width: width * (smallCardCount == 2 ? 0.24 : 0.33))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card<Card: View>(_ pdf: PDFModelData, @ViewBuilder label: @escaping () -> Card) -> some View {
        CardButton(label: label) { onOpen(pdf, $0) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(AppStrings.PDFList.continueReading), \(pdf.displayTitle), \(pdf.pagePosition)")
            .accessibilityAddTraits(.isButton)
    }
}

private struct CardButton<Label: View>: View {
    @ViewBuilder let label: () -> Label
    let action: (CGRect) -> Void

    @State private var frame: CGRect = .zero

    var body: some View {
        Button { action(frame) } label: { label() }
            .buttonStyle(AppPressableStyle())
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }
}

private struct ContinueReadingCard: View {
    let pdf: PDFModelData
    let status: PDFModelData.Status

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.md) {
            if !dynamicTypeSize.isAccessibilitySize {
                CoverView(pdf: pdf).frame(width: 92)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(AppStrings.PDFList.continueReading)
                    .font(AppFonts.footnote)
                    .foregroundColor(AppColors.onPrimary.opacity(0.85))
                Text(pdf.displayTitle)
                    .font(.title3.bold())
                    .foregroundColor(AppColors.onPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(pdf.pagePosition)
                    .font(AppFonts.footnote.monospacedDigit())
                    .foregroundColor(AppColors.onPrimary.opacity(0.85))

                Spacer(minLength: AppSpacing.xs)

                HStack(spacing: AppSpacing.lg) {
                    ReadingBar(progress: pdf.readingProgress ?? 0, track: AppColors.onPrimary.opacity(0.28))
                    Text(AppStrings.PDFList.resume)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(Color(lightHex: 0x383D94, darkHex: 0x383D94))
                        .padding(.horizontal, AppSpacing.lg)
                        .frame(minHeight: 40)
                        .background(AppColors.onPrimary, in: Capsule())
                        .fixedSize()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(maxHeight: .infinity)
        .background(AppColors.feature, in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
    }
}

private struct RecentCard: View {
    let pdf: PDFModelData
    let status: PDFModelData.Status

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(pdf.displayTitle)
                .font(AppFonts.headline)
                .foregroundColor(AppColors.ink)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(pdf.pagePosition)
                .font(AppFonts.footnote.monospacedDigit())
                .foregroundColor(AppColors.inkSecondary)
            Spacer(minLength: AppSpacing.xs)
            ReadingBar(progress: pdf.readingProgress ?? 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
    }
}

private extension PDFModelData {
    var pagePosition: String { AppStrings.PDFInfo.pagePosition(lastOpenedPage, of: totalPageCount) }
}
