//
//  FolderViews.swift
//  PDFViewer
//
//  Folders as paper pockets: the shelf in the library, an open folder's title,
//  and the sheet that moves documents.
//

import SwiftUI

/// A paper pocket with the first few covers looking out over its edge.
struct FolderPocket<Front: View>: View {
    let pdfs: [PDFModelData]
    var scale: CGFloat = 1
    @ViewBuilder let front: () -> Front

    private static var angles: [Double] { [-5, 1, 6] }
    private static var drops: [CGFloat] { [5, 0, 6] }

    var body: some View {
        front()
            .frame(maxWidth: .infinity, minHeight: 76 * scale, alignment: .bottomLeading)
            .background {
                RoundedRectangle(cornerRadius: 18 * scale, style: .continuous)
                    .fill(AppColors.surface)
                    .shadow(color: .black.opacity(0.10), radius: 3 * scale, y: -1)
                    .shadow(color: .black.opacity(0.08), radius: 8 * scale, y: 5 * scale)
            }
            .padding(.top, 28 * scale)
            .background(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(pdfs.prefix(3).enumerated()), id: \.element.key) { index, pdf in
                        CoverView(pdf: pdf, showsRibbon: false)
                            .frame(width: 38 * scale)
                            .rotationEffect(.degrees(Self.angles[index]))
                            .offset(x: (14 + 38 * CGFloat(index)) * scale, y: Self.drops[index] * scale)
                    }
                }
                .accessibilityHidden(true)
            }
    }
}

// MARK: - Shelf

struct FolderShelf: View {
    let controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    let margin: CGFloat
    let isPad: Bool

    @ScaledMetric(relativeTo: .subheadline) private var tileWidth: CGFloat = 140

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xxs) {
            HStack {
                Text(AppStrings.Folders.title)
                    .font(.title3.bold())
                    .lineLimit(1)
                    .layoutPriority(1)
                    .foregroundColor(AppColors.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: AppSpacing.sm)
                if !library.folders.isEmpty {
                    Button(action: controller.startNewFolder) {
                        // Only the plus when large text leaves no room for the words.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.xs) { // a Label is spaced differently inside a List
                                Image(systemName: AppImages.plus)
                                Text(AppStrings.Folders.newFolderTitle).lineLimit(1)
                            }
                            Image(systemName: AppImages.plus)
                        }
                        .font(AppFonts.documentTitle)
                        .foregroundColor(AppColors.accentText)
                        .frame(minWidth: AppSpacing.iconButtonSize, minHeight: AppSpacing.iconButtonSize, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(AppPressableStyle())
                    .accessibilityLabel(AppStrings.Folders.newFolderTitle)
                }
            }
            .frame(minHeight: AppSpacing.iconButtonSize)
            .padding(.horizontal, margin)

            if library.folders.isEmpty {
                NewFolderTile(detail: AppStrings.Folders.newFolderDetail, action: controller.startNewFolder)
                    .frame(maxWidth: isPad ? 380 : .infinity)
                    .padding(.horizontal, margin)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: isPad ? AppSpacing.lg : AppSpacing.md) {
                        ForEach(library.folders) { folder in
                            FolderTile(controller: controller, folder: folder, title: folder.title,
                                       pdfs: library.documents(in: folder))
                                .frame(width: isPad ? tileWidth * 1.2 : tileWidth)
                        }
                    }
                    .padding(.horizontal, margin)
                    .padding(.vertical, AppSpacing.xxs)
                }
                .scrollClipDisabled()
            }
        }
    }
}

/// Tap to open it, or drop covers on it to move them there.
private struct FolderTile: View {
    let controller: LibraryController
    let folder: FolderModelData
    let title: String
    let pdfs: [PDFModelData]

    @State private var isTargeted = false

    var body: some View {
        Button {
            AppHaptics.selection()
            withAnimation(AppAnimations.smoothSpring) { controller.openFolder(folder) }
        } label: {
            FolderPocket(pdfs: pdfs) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(AppFonts.documentTitle)
                        .foregroundColor(AppColors.ink)
                    Text(AppStrings.Folders.documentCount(pdfs.count))
                        .font(AppFonts.footnote)
                        .foregroundColor(AppColors.inkSecondary)
                }
                .lineLimit(1)
                .padding(.horizontal, AppSpacing.md)
                .padding(.vertical, AppSpacing.sm)
            }
            .overlay {
                if isTargeted {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(AppColors.accentText, lineWidth: 3)
                        .padding(.top, 28)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableStyle())
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu { FolderMenu(controller: controller, folder: folder) }
        .onDrop(of: [DraggedDocument.type], isTargeted: $isTargeted) { providers in
            DraggedDocument.load(from: providers) { controller.moveDropped($0, to: folder) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(AppStrings.Folders.documentCount(pdfs.count))")
        .accessibilityAddTraits(.isButton)
    }
}

/// A dashed outline where a folder could be.
private struct NewFolderTile: View {
    var title = AppStrings.Folders.newFolderTitle
    var detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: AppImages.plus)
                    .font(AppFonts.iconMedium.weight(.semibold))
                    .foregroundColor(AppColors.accentText)
                    .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                    .background(AppColors.accentSoft, in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(AppFonts.headline)
                        .foregroundColor(AppColors.accentText)
                    if let detail {
                        Text(detail)
                            .font(AppFonts.subheadline)
                            .foregroundColor(AppColors.inkSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(AppColors.accentText.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(AppPressableStyle())
    }
}

// MARK: - Open folder

/// The name of the open folder, on iPhone.
struct FolderTitle: View {
    let title: String
    let pdfs: [PDFModelData]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .bottom, spacing: AppSpacing.md) {
            if !dynamicTypeSize.isAccessibilitySize {
                FolderPocket(pdfs: pdfs, scale: 0.62) { Color.clear.frame(height: 47) }
                    .frame(width: 88)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.title.bold())
                    .foregroundColor(AppColors.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Text(AppStrings.Folders.documentCount(pdfs.count))
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.inkSecondary)
            }
            Spacer(minLength: 0)
        }
    }
}

struct FolderMenu: View {
    let controller: LibraryController
    let folder: FolderModelData
    /// Only an open folder has its documents on screen to select.
    var isOpen = false

    var body: some View {
        if isOpen, !controller.library.visiblePdfModels.isEmpty {
            Button { controller.library.enterMultiSelectMode() } label: {
                Label(AppStrings.PDFList.selectDocuments, systemImage: AppImages.checkCircleOutline)
            }
        }
        Button { controller.startRenaming(folder) } label: {
            Label(AppStrings.Folders.renameTitle, systemImage: AppImages.pencil)
        }
        Button(role: .destructive) { controller.folderToDelete = folder } label: {
            Label(AppStrings.Folders.delete, systemImage: AppImages.trash)
        }
    }
}

/// Swiping in from the left edge, like going back anywhere else on iPhone.
struct EdgeSwipe: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let action: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIScreenEdgePanGestureRecognizer {
        let recognizer = UIScreenEdgePanGestureRecognizer()
        recognizer.edges = .left
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        if recognizer.state == .ended, recognizer.translation(in: recognizer.view).x > 60 { action() }
    }
}

// MARK: - Moving

struct MoveToFolderSheet: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel

    private var pdfs: [PDFModelData] { controller.pdfsToMove }

    private func holdsAll(_ folder: FolderModelData) -> Bool {
        !pdfs.isEmpty && pdfs.allSatisfy { folder.pdfIds.contains($0.key) }
    }

    private var currentFolders: [FolderModelData] {
        library.folders.filter { folder in pdfs.contains { folder.pdfIds.contains($0.key) } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.sm) {
                if let first = pdfs.first {
                    CoverView(pdf: first, showsRibbon: false).frame(width: 38)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(AppStrings.Folders.moveToFolder)
                        .font(AppFonts.modalTitle)
                        .foregroundColor(AppColors.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(pdfs.count == 1 ? pdfs[0].displayTitle : AppStrings.Folders.documentCount(pdfs.count))
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button { controller.pdfsToMove = [] } label: {
                    Image(systemName: AppImages.close)
                        .font(AppFonts.iconSmall)
                        .foregroundColor(AppColors.inkSecondary)
                        .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                        .background(AppColors.fill, in: Circle())
                }
                .buttonStyle(AppPressableStyle())
                .accessibilityLabel(AppStrings.Navigation.close)
            }

            if !library.folders.isEmpty {
                VStack(spacing: 0) {
                    ForEach(library.folders) { folder in
                        row(folder)
                        if folder != library.folders.last { AppColors.separator.frame(height: 0.5) }
                    }
                }
            }

            NewFolderTile(title: AppStrings.Folders.newFolder(with: pdfs.count)) {
                controller.startNewFolder(for: pdfs)
            }

            if !currentFolders.isEmpty {
                AppTextButton(title: AppStrings.Folders.takeOut(of: currentFolders)) { controller.move(to: nil) }
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(AppSpacing.lg)
        .fittedSheet()
    }

    private func row(_ folder: FolderModelData) -> some View {
        let isCurrent = holdsAll(folder)
        let documents = library.documents(in: folder)
        return Button { controller.move(to: folder) } label: {
            HStack(spacing: AppSpacing.md) {
                FolderPocket(pdfs: documents, scale: 0.42) { Color.clear.frame(height: 32) }
                    .frame(width: 58)
                VStack(alignment: .leading, spacing: 0) {
                    Text(folder.title)
                        .font(AppFonts.headline)
                        .foregroundColor(AppColors.ink)
                        .lineLimit(1)
                    Text(isCurrent ? AppStrings.Folders.current : AppStrings.Folders.documentCount(documents.count))
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.inkSecondary)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: AppImages.check)
                        .font(AppFonts.iconMedium.weight(.semibold))
                        .foregroundColor(AppColors.accentText)
                }
            }
            .padding(.vertical, AppSpacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableStyle())
        .disabled(isCurrent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
