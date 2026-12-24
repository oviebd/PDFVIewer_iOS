//
//  PDFImportView.swift
//  PDFViewer
//
//  Created by Antigravity on 8/2/26.
//

import SwiftUI

/// Shows each file as it is added, with its cover once it has been read.
struct PDFImportView: View {
    @StateObject var viewModel: PDFImportViewModel
    @Environment(\.dismiss) private var dismiss

    private var isFinished: Bool { viewModel.isCompleted || viewModel.isCancelled }

    private var subtitle: String? {
        if viewModel.isCancelled { return AppStrings.Import.stopped }
        if !viewModel.isCompleted {
            return AppStrings.Import.progress(added: viewModel.successCount,
                                              remaining: viewModel.totalCount - viewModel.finishedCount)
        }
        let skipped = viewModel.totalCount - viewModel.successCount
        return skipped == 0 ? nil : AppStrings.Import.skipped(skipped)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, AppSpacing.lg)
                .padding(.top, AppSpacing.xl)
                .padding(.bottom, AppSpacing.md)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.importItems) { item in
                        ImportRow(item: item, isStopped: viewModel.isCancelled)
                        if item.id != viewModel.importItems.last?.id {
                            Divider().padding(.leading, 74)
                        }
                    }
                }
                .background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppSpacing.radiusGroup, style: .continuous))
                .padding(.horizontal, AppSpacing.lg)
                .padding(.bottom, AppSpacing.lg)
            }
        }
        .background(AppColors.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .interactiveDismissDisabled(viewModel.isImporting)
        .onAppear(perform: viewModel.startImport)
        .onChange(of: viewModel.isCompleted) {
            // Nothing to report: get out of the way.
            guard viewModel.successCount == viewModel.totalCount else { return }
            AppHaptics.success()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { dismiss() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(isFinished ? AppStrings.Import.finishedTitle(viewModel.successCount)
                                    : AppStrings.Import.title(viewModel.totalCount))
                        .font(.title2.bold())
                        .foregroundColor(AppColors.ink)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppFonts.subheadline)
                            .foregroundColor(AppColors.inkSecondary)
                    }
                }
                Spacer()
                Button {
                    isFinished ? dismiss() : viewModel.cancelImport()
                } label: {
                    Text(isFinished ? AppStrings.Navigation.done : AppStrings.Navigation.cancel)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(AppColors.accentText)
                        .frame(minWidth: AppSpacing.iconButtonSize, minHeight: AppSpacing.iconButtonSize, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if !isFinished {
                ProgressView(value: Double(viewModel.finishedCount), total: Double(max(1, viewModel.totalCount)))
                    .tint(AppColors.accentText)
                    .animation(AppAnimations.smoothSpring, value: viewModel.finishedCount)
            }
        }
    }
}

private struct ImportRow: View {
    let item: ImportItem
    let isStopped: Bool

    private var detail: String {
        switch item.status {
        case .pending: return isStopped ? AppStrings.Import.notAdded : AppStrings.Import.waiting
        case .importing: return AppStrings.Import.adding
        case .success: return item.pdf.map { AppStrings.PDFInfo.pageCount($0.totalPageCount) } ?? AppStrings.Import.success
        case .failed(let reason): return reason
        case .duplicate: return AppStrings.Import.alreadyInLibrary
        }
    }

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Group {
                if let pdf = item.pdf {
                    CoverView(pdf: pdf)
                } else {
                    RoundedRectangle(cornerRadius: AppSpacing.radiusCover, style: .continuous)
                        .fill(AppColors.fill)
                        .aspectRatio(AppSpacing.coverAspectRatio, contentMode: .fit)
                }
            }
            .frame(width: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.pdf?.displayTitle ?? item.fileName)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(AppFonts.metadata)
                    .foregroundColor(AppColors.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if item.status == .importing, !isStopped {
                ProgressView()
            } else {
                Image(systemName: item.status.iconName)
                    .font(AppFonts.iconLarge)
                    .foregroundColor(item.status.iconColor)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
        .accessibilityElement(children: .combine)
    }
}
