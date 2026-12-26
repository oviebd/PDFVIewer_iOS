//
//  LibraryItems.swift
//  PDFViewer
//
//  One document in the library, as a cover in the grid or a row in the list.
//

import SwiftUI

/// What the grid and the list both need to know about a document.
struct LibraryItem {
    let pdf: PDFModelData
    let isSelecting: Bool
    let isSelected: Bool
    let isBackedUp: Bool
    private let status: PDFModelData.Status

    init(pdf: PDFModelData, isSelecting: Bool, isSelected: Bool, isBackedUp: Bool) {
        self.pdf = pdf
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.isBackedUp = isBackedUp
        status = pdf.status
    }

    /// Progress or page count, never both.
    var detail: String {
        pdf.readingProgress.map(AppStrings.PDFInfo.percentRead) ?? AppStrings.PDFInfo.pageCount(pdf.totalPageCount)
    }

    var accessibilityLabel: String {
        [pdf.displayTitle, detail,
         pdf.isFavorite ? AppStrings.Actions.favorite : nil,
         isBackedUp ? AppStrings.Cloud.backedUp : nil]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

struct LibraryGridCell: View {
    let item: LibraryItem

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            CoverView(pdf: item.pdf, isSelected: item.isSelected)
                .overlay(alignment: .bottomTrailing) {
                    if item.isSelecting {
                        SelectionMark(isSelected: item.isSelected).padding(6)
                    }
                }

            VStack(alignment: .leading, spacing: 1) {
                Text(item.pdf.displayTitle)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)

                HStack(spacing: AppSpacing.xxs) {
                    Text(item.detail).lineLimit(1)
                    StatusIcons(item: item)
                }
                .font(AppFonts.metadata)
                .foregroundColor(AppColors.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct LibraryListRow: View {
    let item: LibraryItem

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            if item.isSelecting { SelectionMark(isSelected: item.isSelected) }

            CoverView(pdf: item.pdf)
                .frame(width: AppSpacing.thumbnailWidth)

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(item.pdf.displayTitle)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)

                Group {
                    if let progress = item.pdf.readingProgress {
                        ReadingBar(progress: progress).padding(.vertical, 2)
                    } else {
                        Text(AppStrings.PDFInfo.pageCount(item.pdf.totalPageCount))
                    }
                    if let opened = item.pdf.lastOpenTime {
                        Text("\(AppStrings.PDFInfo.opened) \(opened.timeAgoDisplay())")
                    } else {
                        Text(AppStrings.PDFInfo.notOpened)
                    }
                }
                .font(AppFonts.metadata)
                .foregroundColor(AppColors.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            StatusIcons(item: item)
                .font(AppFonts.subheadline)
        }
        .padding(.vertical, AppSpacing.xs)
        .contentShape(Rectangle())
    }
}

private struct StatusIcons: View {
    let item: LibraryItem

    var body: some View {
        HStack(spacing: AppSpacing.xxs) {
            if item.isBackedUp {
                Image(systemName: AppImages.cloudDone).foregroundColor(AppColors.inkSecondary)
            }
            if item.pdf.isFavorite {
                Image(systemName: AppImages.heartFill).foregroundColor(AppColors.accentText)
            }
        }
    }
}

struct SelectionMark: View {
    let isSelected: Bool

    var body: some View {
        Image(systemName: isSelected ? AppImages.checkCircle : AppImages.circle)
            .symbolRenderingMode(.palette)
            .foregroundStyle(isSelected ? AppColors.onPrimary : AppColors.inkSecondary,
                             isSelected ? AppColors.accent : AppColors.surface)
            .font(AppFonts.selectionIcon)
            .background(AppColors.surface, in: Circle())
    }
}

/// How far you got, as a thin coral line.
struct ReadingBar: View {
    let progress: Double
    var track = AppColors.fill

    var body: some View {
        Capsule()
            .fill(track)
            .frame(height: 4)
            .overlay(alignment: .leading) {
                GeometryReader { geometry in
                    Capsule()
                        .fill(AppColors.ribbon)
                        .frame(width: max(4, geometry.size.width * progress))
                }
            }
            .accessibilityHidden(true)
    }
}

extension Date {
    func timeAgoDisplay() -> String {
        // The formatter would say "in 0 seconds" for something opened this moment.
        if Date().timeIntervalSince(self) < 60 { return AppStrings.PDFInfo.justNow }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
