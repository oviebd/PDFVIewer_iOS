//
//  LibraryContentView.swift
//  PDFViewer
//
//  The scrolling part of the library: Continue reading, then covers or rows.
//

import SwiftUI
import UniformTypeIdentifiers

struct LibraryContentView<Header: View>: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    let layoutMode: LibraryLayoutMode
    let isPad: Bool
    var showsFolders = true
    /// Stays at the top while the documents scroll under it.
    @ViewBuilder let pinnedHeader: () -> Header

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var width: CGFloat = 0

    private var margin: CGFloat { isPad ? 32 : AppSpacing.lg }
    private var spacing: CGFloat { isPad ? AppSpacing.xl : AppSpacing.md }

    private var columnCount: Int {
        var smallest: CGFloat = isPad ? 150 : 104
        if dynamicTypeSize.isAccessibilitySize { smallest *= 1.45 }
        let fitting = Int((width - margin * 2 + spacing) / (smallest + spacing))
        return min(8, max(2, fitting))
    }

    private var showsContinueReading: Bool {
        library.currentSelection == .all && library.searchText.isEmpty
            && !library.isMultiSelectMode && !library.recentlyOpened.isEmpty
    }

    private var showsShelf: Bool {
        showsFolders && !library.currentSelection.isFolder && library.searchText.isEmpty && !library.isMultiSelectMode
    }

    /// Nothing above the covers, so they need room for their ribbons.
    private var startsWithCovers: Bool {
        !showsContinueReading && !showsShelf
            && (isPad || library.currentSelection.isFolder || library.isMultiSelectMode)
    }

    var body: some View {
        Group {
            switch layoutMode {
            case .grid: grid
            case .list: list
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    // MARK: - Grid

    private var grid: some View {
        ScrollView {
            VStack(spacing: 0) {
                continueReading
                folders
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: columnCount),
                    spacing: AppSpacing.lg,
                    pinnedViews: .sectionHeaders
                ) {
                    Section {
                        if library.isLoading {
                            ForEach(0 ..< columnCount * 3, id: \.self) { _ in placeholder }
                        } else {
                            ForEach(library.visiblePdfModels, id: \.key) { pdf in
                                LibraryDocumentButton(controller: controller, library: library, pdf: pdf) {
                                    LibraryGridCell(item: $0)
                                }
                            }
                        }
                    } header: {
                        pinnedHeader().padding(.horizontal, -margin)
                    }
                }
                .padding(.horizontal, margin)
                .padding(.top, startsWithCovers ? AppSpacing.sm : 0)
                .padding(.bottom, AppSpacing.xl)

                emptyMessage
            }
        }
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: AppSpacing.radiusCover, style: .continuous)
            .fill(AppColors.fill)
            .aspectRatio(AppSpacing.coverAspectRatio, contentMode: .fit)
            .accessibilityHidden(true)
    }

    // MARK: - List

    private var list: some View {
        List {
            continueReading
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            folders
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

            Section {
                ForEach(library.visiblePdfModels, id: \.key) { pdf in
                    LibraryDocumentButton(controller: controller, library: library, pdf: pdf) {
                        LibraryListRow(item: $0)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if !library.isMultiSelectMode {
                            Button { controller.pdfsToDelete = [pdf] } label: {
                                Label(AppStrings.Actions.delete, systemImage: AppImages.trash)
                            }
                            .tint(AppColors.error)
                            Button { controller.pdfsToMove = [pdf] } label: {
                                Label(AppStrings.Actions.move, systemImage: AppImages.folder)
                            }
                            .tint(AppColors.accent)
                        }
                    }
                    .swipeActions(edge: .leading) {
                        if !library.isMultiSelectMode {
                            Button { library.toggleFavorite(for: pdf) } label: {
                                Label(AppStrings.Actions.favorite, systemImage: pdf.isFavorite ? "heart.slash" : AppImages.heart)
                            }
                            .tint(AppColors.accent)
                        }
                    }
                }
                emptyMessage
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
            } header: {
                pinnedHeader()
                    .textCase(nil)
                    .listRowInsets(EdgeInsets())
            }
            .listRowInsets(EdgeInsets(top: 0, leading: margin, bottom: 0, trailing: margin))
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .listSectionSpacing(0)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListHeaderHeight, 0)
        .environment(\.defaultMinListRowHeight, 0)
    }

    // MARK: - Shared parts

    @ViewBuilder
    private var continueReading: some View {
        if showsContinueReading {
            ContinueReadingSection(documents: library.recentlyOpened, isPad: isPad, width: width - margin * 2) {
                controller.open($0, from: $1)
            }
            .padding(.horizontal, margin)
            .padding(.top, AppSpacing.xxs)
            .padding(.bottom, isPad ? AppSpacing.xl : AppSpacing.sm)
        }
    }

    @ViewBuilder
    private var folders: some View {
        if showsShelf {
            FolderShelf(controller: controller, library: library, margin: margin, isPad: isPad)
                .padding(.bottom, isPad ? AppSpacing.xl : AppSpacing.sm)
        }
    }

    @ViewBuilder
    private var emptyMessage: some View {
        if !library.isLoading, library.visiblePdfModels.isEmpty {
            Group {
                if !library.searchText.isEmpty {
                    ContentUnavailableView.search(text: library.searchText)
                } else {
                    switch library.currentSelection {
                    case .all:
                        EmptyView()
                    case .favorite:
                        ContentUnavailableView(AppStrings.EmptyState.noFavoritesTitle, systemImage: AppImages.heart,
                                               description: Text(AppStrings.EmptyState.noFavoritesSubtitle))
                    case .recent:
                        ContentUnavailableView(AppStrings.EmptyState.noRecentTitle, systemImage: AppImages.clock,
                                               description: Text(AppStrings.EmptyState.noRecentSubtitle))
                    case .folder:
                        ContentUnavailableView(AppStrings.EmptyState.emptyFolderTitle, systemImage: AppImages.folder,
                                               description: Text(AppStrings.EmptyState.emptyFolderSubtitle))
                    }
                }
            }
            .padding(.top, AppSpacing.xxxl)
        }
    }
}

// MARK: - One document

/// Tapping, press and hold, dragging and VoiceOver, the same for covers and rows.
private struct LibraryDocumentButton<Label: View>: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    let pdf: PDFModelData
    @ViewBuilder let label: (LibraryItem) -> Label

    @State private var frame: CGRect = .zero

    var body: some View {
        let item = LibraryItem(pdf: pdf, isSelecting: library.isMultiSelectMode,
                               isSelected: library.isMultiSelectMode && library.selectedPDFKeys.contains(pdf.key),
                               isBackedUp: library.uploadedKeys.contains(pdf.key))
        Button {
            if library.isMultiSelectMode {
                AppHaptics.selection()
                library.toggleSelection(for: pdf.key)
            } else {
                controller.open(pdf, from: frame)
            }
        } label: {
            label(item)
        }
        .buttonStyle(AppPressableStyle())
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .contextMenu { if !library.isMultiSelectMode { menu } }
        .onDrag { DraggedDocument.provider(for: pdf) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityAddTraits(item.isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var menu: some View {
        Button { library.enterMultiSelectMode(with: pdf.key) } label: {
            SwiftUI.Label(AppStrings.Actions.select, systemImage: AppImages.checkCircleOutline)
        }
        Button { library.toggleFavorite(for: pdf) } label: {
            SwiftUI.Label(pdf.isFavorite ? AppStrings.Actions.unfavorite : AppStrings.Actions.favorite,
                          systemImage: pdf.isFavorite ? "heart.slash" : AppImages.heart)
        }
        Button { controller.pdfsToMove = [pdf] } label: {
            SwiftUI.Label(AppStrings.Actions.move, systemImage: AppImages.folder)
        }
        Button { controller.backUp([pdf]) } label: {
            SwiftUI.Label(AppStrings.Actions.backUp, systemImage: AppImages.cloudUpload)
        }
        Button(role: .destructive) { controller.pdfsToDelete = [pdf] } label: {
            SwiftUI.Label(AppStrings.Actions.delete, systemImage: AppImages.trash)
        }
    }
}

/// A cover on its way to a folder. Only this app can see it.
enum DraggedDocument {
    static let type = UTType.utf8PlainText

    static func provider(for pdf: PDFModelData) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.suggestedName = pdf.displayTitle
        provider.registerObject(pdf.key as NSString, visibility: .ownProcess)
        return provider
    }

    static func load(from providers: [NSItemProvider], _ action: @escaping @MainActor (String) -> Void) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else { return false }
        _ = provider.loadObject(ofClass: NSString.self) { key, _ in
            guard let key = key as? String else { return }
            Task { @MainActor in action(key) }
        }
        return true
    }
}
