//
//  LibraryControls.swift
//  PDFViewer
//
//  Search, view options, collection tabs and the selection bar.
//

import SwiftUI

struct LibrarySearchField: View {
    @Binding var text: String
    @FocusState.Binding var isFocused: Bool
    var prompt = AppStrings.PDFList.searchPrompt

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            Image(systemName: AppImages.search)
                .font(AppFonts.iconSmall)
                .foregroundColor(AppColors.inkSecondary)
                .accessibilityHidden(true)

            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(AppColors.inkSecondary))
                .accessibilityLabel(prompt)
                .font(AppFonts.body)
                .foregroundColor(AppColors.ink)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(AppColors.inkSecondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppStrings.PDFList.clearSearch)
            }
        }
        .padding(.leading, AppSpacing.md)
        .padding(.trailing, AppSpacing.xs)
        .frame(minHeight: AppSpacing.barHeight)
        .contentShape(Capsule())
        .onTapGesture { isFocused = true }
        .floatingChrome()
    }
}

/// Layout, sort order, selecting and new folders.
struct LibraryOptionsMenu<Label: View>: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    @Binding var layoutMode: LibraryLayoutMode
    @ViewBuilder let label: () -> Label

    var body: some View {
        Menu {
            Picker(AppStrings.PDFList.layout, selection: $layoutMode) {
                SwiftUI.Label(AppStrings.PDFList.layoutGrid, systemImage: AppImages.squareGrid2x2).tag(LibraryLayoutMode.grid)
                SwiftUI.Label(AppStrings.PDFList.layoutList, systemImage: AppImages.listBullet).tag(LibraryLayoutMode.list)
            }
            Section(AppStrings.PDFList.sortBy) {
                Picker(AppStrings.PDFList.sortBy, selection: $library.sortOrder) {
                    ForEach(LibrarySortOrder.allCases) { Text($0.title).tag($0) }
                }
            }
            Section {
                Button { library.enterMultiSelectMode() } label: {
                    SwiftUI.Label(AppStrings.PDFList.selectDocuments, systemImage: AppImages.checkCircleOutline)
                }
                Button(action: controller.startNewFolder) {
                    SwiftUI.Label(AppStrings.Folders.newFolderTitle, systemImage: AppImages.folderAdd)
                }
            }
        } label: {
            label()
        }
        .accessibilityLabel(AppStrings.PDFList.viewOptions)
    }
}

/// All, Favorites and Recent, as plain text tabs.
struct CollectionTabs: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel

    @Namespace private var underline

    private var collections: [PDFListSelection] {
        [.all, .favorite, .recent]
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.xl) {
                ForEach(collections, id: \.self, content: tab)
            }
            .padding(.horizontal, AppSpacing.lg)
        }
        // Not a Divider: inside a list row that one stands upright.
        .overlay(alignment: .bottom) { AppColors.separator.frame(height: 0.5) }
        .background(AppColors.ground)
    }

    private func count(of collection: PDFListSelection) -> Int? {
        switch collection {
        case .all: library.allPdfModels.count
        case .favorite: library.allPdfModels.filter(\.isFavorite).count
        default: nil
        }
    }

    private func tab(_ collection: PDFListSelection) -> some View {
        let isSelected = library.currentSelection == collection
        return Button {
            AppHaptics.selection()
            withAnimation(AppAnimations.quickSpring) { library.updateSelection(collection) }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(collection == .all ? AppStrings.Filters.all : collection.title)
                    .font(AppFonts.subheadline.weight(isSelected ? .bold : .regular))
                    .foregroundColor(isSelected ? AppColors.ink : AppColors.inkSecondary)
                if let count = count(of: collection) {
                    Text(count.formatted())
                        .font(AppFonts.footnote.monospacedDigit())
                        .foregroundColor(AppColors.inkSecondary)
                }
            }
            .frame(minWidth: AppSpacing.iconButtonSize, minHeight: AppSpacing.iconButtonSize, alignment: .leading)
            .overlay(alignment: .bottom) {
                if isSelected {
                    Rectangle()
                        .fill(AppColors.ink)
                        .frame(height: 2)
                        .matchedGeometryEffect(id: "underline", in: underline)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Selecting

/// Cancel, how many are selected, and Select all.
struct LibrarySelectionHeader: View {
    @ObservedObject var library: PDFListViewModel

    private var isAllSelected: Bool {
        !library.visiblePdfModels.isEmpty && library.selectedPDFKeys.count == library.visiblePdfModels.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                pill(AppStrings.Navigation.cancel, action: library.exitMultiSelectMode)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                pill(isAllSelected ? AppStrings.PDFList.deselectAll : AppStrings.PDFList.selectAll) {
                    isAllSelected ? library.deselectAll() : library.selectAll()
                }
                .keyboardShortcut("a")
            }
            Text(AppStrings.PDFList.selectedCount(library.selectedPDFKeys.count))
                .font(.title2.bold())
                .foregroundColor(AppColors.ink)
                .contentTransition(.numericText())
                .animation(AppAnimations.quickSpring, value: library.selectedPDFKeys.count)
        }
    }

    private func pill(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFonts.documentTitle)
                .foregroundColor(AppColors.ink)
                .padding(.horizontal, AppSpacing.lg)
                .frame(minHeight: AppSpacing.iconButtonSize)
                .contentShape(Capsule())
                .floatingChrome()
        }
        .buttonStyle(AppPressableStyle())
    }
}

/// Move, Back up and Delete, floating at the bottom.
struct LibrarySelectionBar: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel

    private var selected: [PDFModelData] {
        library.visiblePdfModels.filter { library.selectedPDFKeys.contains($0.key) }
    }

    var body: some View {
        HStack(spacing: 0) {
            button(AppStrings.Actions.move, AppImages.folder) { controller.pdfsToMove = selected }
            button(AppStrings.Actions.backUp, AppImages.cloudUpload) { controller.backUp(selected) }
            button(AppStrings.Actions.delete, AppImages.trash, tint: AppColors.error) { controller.pdfsToDelete = selected }
        }
        .padding(.vertical, AppSpacing.xs)
        .frame(maxWidth: AppSpacing.modalMaxWidth)
        .floatingChrome(in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
        .disabled(library.selectedPDFKeys.isEmpty)
    }

    private func button(_ title: String, _ icon: String, tint: Color = AppColors.ink,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.xxs) {
                Image(systemName: icon).font(AppFonts.iconMedium)
                Text(title).font(AppFonts.caption.weight(.semibold))
            }
            .foregroundColor(tint)
            .opacity(library.selectedPDFKeys.isEmpty ? 0.4 : 1)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(AppPressableStyle())
    }
}

// MARK: - Empty library

/// Three sheets of paper with a ribbon.
struct PaperStack: View {
    var left = AppColors.accentSoft
    var right = AppColors.surface

    var body: some View {
        ZStack {
            PaperSheet.outline.fill(left).rotationEffect(.degrees(-10)).offset(x: -26, y: 10)
            PaperSheet.outline.fill(right).rotationEffect(.degrees(9)).offset(x: 26, y: 10)
            PaperSheet()
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.12), radius: 16, y: 10)
        .frame(width: 134, height: 172)
        .accessibilityHidden(true)
    }
}

/// The page on the app icon. Made for 134 by 172 points.
struct PaperSheet: View {
    var ribbonLength: CGFloat = 78

    static let outline = RoundedRectangle(cornerRadius: 10, style: .continuous)

    var body: some View {
        Self.outline.fill(AppColors.surface)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 11) {
                    line(56, AppColors.accent).frame(height: 8)
                    line(62, AppColors.fill)
                    line(62, AppColors.fill)
                    line(96, AppColors.feature)
                        .background {
                            Capsule().fill(AppColors.iconHighlight)
                                .padding(.horizontal, -7)
                                .padding(.vertical, -6)
                        }
                    line(60, AppColors.fill)
                }
                .padding(18)
                .padding(.top, 6)
            }
            .overlay(alignment: .topTrailing) {
                RibbonShape(notch: 9)
                    .fill(AppColors.ribbon)
                    .frame(width: 18, height: ribbonLength)
                    .offset(x: -18, y: -8)
            }
    }

    private func line(_ width: CGFloat, _ color: Color) -> some View {
        Capsule().fill(color).frame(width: width, height: 6)
    }
}
