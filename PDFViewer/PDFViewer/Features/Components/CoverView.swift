//
//  CoverView.swift
//  PDFViewer
//
//  A document's first page, with its reading ribbon and selection state.
//

import SwiftUI

struct CoverView: View {
    let pdf: PDFModelData
    let isSelected: Bool
    let showsRibbon: Bool
    private let status: PDFModelData.Status

    @Environment(\.displayScale) private var displayScale
    @State private var width: CGFloat = 0
    @State private var loaded: (id: String, cover: ThumbnailStore.Cover)?

    init(pdf: PDFModelData, isSelected: Bool = false, showsRibbon: Bool = true) {
        self.pdf = pdf
        self.isSelected = isSelected
        self.showsRibbon = showsRibbon
        status = pdf.status
    }

    private var store: ThumbnailStore { .shared }

    private var cover: ThumbnailStore.Cover? {
        loaded?.id == pdf.cacheID ? loaded?.cover : nil
    }

    private var image: UIImage? {
        cover?.image ?? store.coverInMemory(for: pdf.cacheID)
    }

    private struct LoadRequest: Hashable {
        let id: String
        let pixelWidth: Int
    }

    var body: some View {
        page
            .aspectRatio(AppSpacing.coverAspectRatio, contentMode: .fit)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .overlay(alignment: .topTrailing) { ribbon }
            .opacity(cover?.isMissing == true ? 0.42 : 1)
            .overlay { if isSelected { selection } }
            .task(id: LoadRequest(id: pdf.cacheID, pixelWidth: ThumbnailStore.bucket(for: width * displayScale))) {
                guard width > 0 else { return }
                let id = pdf.cacheID
                let cover = await store.cover(for: pdf.coverSource, pixelWidth: width * displayScale)
                guard !Task.isCancelled, let cover else { return }
                loaded = (id, cover)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(pdf.readingProgress.map(AppStrings.PDFInfo.percentRead) ?? "")
            .accessibilityHidden(!showsRibbon || pdf.readingProgress == nil)
    }

    private var page: some View {
        Rectangle()
            .fill(AppColors.fill)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: AppImages.document)
                        .font(AppFonts.iconLarge)
                        .foregroundColor(AppColors.placeholder)
                }
            }
            .clipShape(outline)
            .overlay(outline.stroke(AppColors.separator.opacity(0.3), lineWidth: AppSpacing.borderThin))
            .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
            .shadow(color: .black.opacity(0.10), radius: 10, y: 6)
    }

    @ViewBuilder
    private var ribbon: some View {
        if showsRibbon, let progress = pdf.readingProgress, width > 0 {
            RibbonProgress(progress: progress, coverHeight: width / AppSpacing.coverAspectRatio)
                .padding(.trailing, width * 0.08)
                .offset(y: -min(4, width * 0.04))
        }
    }

    private var selection: some View {
        RoundedRectangle(cornerRadius: AppSpacing.radiusCover + 3, style: .continuous)
            .stroke(AppColors.accent, lineWidth: 3)
            .padding(-4.5)
    }

    private var outline: RoundedRectangle {
        RoundedRectangle(cornerRadius: AppSpacing.radiusCover, style: .continuous)
    }
}

#Preview {
    HStack(spacing: AppSpacing.xl) {
        CoverView(pdf: samplePDFModelData)
        CoverView(pdf: samplePDFModelData, isSelected: true)
    }
    .padding(AppSpacing.xl)
    .background(AppColors.ground)
}
