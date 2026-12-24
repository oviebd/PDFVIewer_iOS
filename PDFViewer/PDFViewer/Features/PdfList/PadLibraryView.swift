//
//  PadLibraryView.swift
//  PDFViewer
//
//  iPad library: a sidebar for getting around, and the whole library beside it.
//

import SwiftUI

struct PadLibraryView: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    @ObservedObject var plan: SubscriptionPlanViewModel

    @AppStorage("librarySidebarVisible") private var isSidebarPinned = true
    /// In a narrow window the sidebar slides over the library instead of beside it.
    @State private var isSidebarOver = false
    @State private var width: CGFloat = 0

    private var isWide: Bool { width >= 1000 }
    private var showsSidebar: Bool { isWide ? isSidebarPinned : isSidebarOver }

    var body: some View {
        HStack(spacing: 0) {
            if isWide, isSidebarPinned {
                sidebar.transition(.move(edge: .leading))
            }
            detail
                .accessibilityHidden(!isWide && isSidebarOver)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
        }
        .overlay(alignment: .leading) {
            if !isWide, isSidebarOver {
                ZStack(alignment: .leading) {
                    AppColors.scrim.opacity(0.6)
                        .ignoresSafeArea()
                        .onTapGesture { isSidebarOver = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    sidebar.transition(.move(edge: .leading))
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .animation(AppAnimations.smoothSpring, value: isSidebarOver)
        .animation(AppAnimations.smoothSpring, value: isSidebarPinned)
        .onChange(of: library.currentSelection) { isSidebarOver = false }
        .onChange(of: controller.path) { isSidebarOver = false }
        .appScreenBackground()
    }

    private var sidebar: some View {
        LibrarySidebar(controller: controller, library: library, onHide: toggleSidebar)
    }

    private func toggleSidebar() {
        if isWide { isSidebarPinned.toggle() } else { isSidebarOver.toggle() }
    }

    @ViewBuilder
    private var detail: some View {
        switch controller.path.last {
        case nil:
            PadLibraryDetail(controller: controller, library: library, showsSidebar: showsSidebar, onSidebar: toggleSidebar)
        case .settings:
            page(AppStrings.Settings.title) { SettingsView(controller: controller, library: library) }
        case .backup:
            page(AppStrings.Cloud.backupTitle) { CloudBrowseView(controller: controller, cloud: controller.cloud, library: library) }
        }
    }

    private func page<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: AppSpacing.sm) {
                if !showsSidebar { SidebarButton(action: toggleSidebar) }
                PadTitle(title: title)
                Spacer(minLength: 0)
            }
            .frame(minHeight: AppSpacing.barHeight)
            .padding(.horizontal, AppSpacing.pageMargin(isPad: true))
            .padding(.vertical, AppSpacing.md)
            content()
        }
    }
}

private struct PadTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(AppFonts.screenTitle)
            .foregroundColor(AppColors.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SidebarButton: View {
    let action: () -> Void

    var body: some View {
        ControlButton(systemName: AppImages.sidebar, accessibilityLabel: AppStrings.PDFList.showSidebar, action: action)
            .keyboardShortcut("s", modifiers: [.command, .control])
    }
}

// MARK: - Library

private struct PadLibraryDetail: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    let showsSidebar: Bool
    let onSidebar: () -> Void

    @AppStorage(LibraryLayoutMode.storageKey) private var layoutMode = LibraryLayoutMode.grid
    @FocusState private var isSearching: Bool
    @State private var isDropTarget = false

    private var isEmpty: Bool { !library.isLoading && library.allPdfModels.isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if library.isMultiSelectMode { LibrarySelectionHeader(library: library) } else { header }
            }
            .padding(.horizontal, AppSpacing.pageMargin(isPad: true))
            .padding(.top, AppSpacing.md)
            .padding(.bottom, AppSpacing.md)

            if isEmpty {
                empty
            } else {
                LibraryContentView(controller: controller, library: library, layoutMode: layoutMode, isPad: true,
                                   showsFolders: !showsSidebar) {
                    EmptyView()
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if library.isMultiSelectMode {
                LibrarySelectionBar(controller: controller, library: library)
                    .padding(.bottom, AppSpacing.md)
                    .transition(AppAnimations.slideUp)
            }
        }
        .animation(AppAnimations.smoothSpring, value: library.isMultiSelectMode)
        .overlay {
            if isDropTarget, !isEmpty {
                RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous)
                    .stroke(AppColors.accentText, lineWidth: 3)
                    .padding(AppSpacing.xs)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.pdf], isTargeted: $isDropTarget, perform: controller.importDropped)
    }

    private var header: some View {
        HStack(spacing: AppSpacing.sm) {
            if !showsSidebar {
                SidebarButton(action: onSidebar)
                if library.currentSelection.isFolder {
                    ControlButton(systemName: AppImages.back, accessibilityLabel: AppStrings.Viewer.back,
                                  action: controller.closeFolder)
                }
            }
            PadTitle(title: library.currentSelection.title)

            Spacer(minLength: AppSpacing.sm)

            if !isEmpty {
                LibrarySearchField(text: $library.searchText, isFocused: $isSearching,
                                   prompt: library.currentSelection.searchPrompt)
                    .frame(maxWidth: 260)
                    .background {
                        Button("") { isSearching = true }.keyboardShortcut("f").opacity(0).accessibilityHidden(true)
                    }

                LibraryOptionsMenu(controller: controller, library: library, layoutMode: $layoutMode) {
                    barIcon(AppImages.viewOptions)
                }

                if case .folder(let folder) = library.currentSelection {
                    Menu { FolderMenu(controller: controller, folder: folder, isOpen: true) } label: { barIcon(AppImages.menuDots) }
                        .accessibilityLabel(AppStrings.Folders.options)
                }

                Button(action: controller.startImport) {
                    Label(AppStrings.PDFList.importShort, systemImage: AppImages.plus)
                        .font(AppFonts.headline)
                        .foregroundColor(AppColors.onPrimary)
                        .padding(.horizontal, AppSpacing.lg)
                        .frame(minHeight: AppSpacing.barHeight)
                        .background(AppColors.accent, in: Capsule())
                        .fixedSize()
                }
                .buttonStyle(AppPressableStyle())
                .keyboardShortcut("o")
            }
        }
    }

    private func barIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(AppFonts.iconMedium)
            .foregroundColor(AppColors.ink)
            .frame(width: AppSpacing.barHeight, height: AppSpacing.barHeight)
            .contentShape(Circle())
            .floatingChrome(in: Circle())
    }

    private var empty: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 72) { PaperStack(); emptyText(.leading) }
            VStack(spacing: AppSpacing.xxxl) { PaperStack(); emptyText(.center) }
        }
        .padding(AppSpacing.xxxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(isDropTarget ? AppColors.accentSoft : AppColors.accentSoft.opacity(0.4))
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(AppColors.accentText.opacity(isDropTarget ? 1 : 0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
        }
        .padding([.horizontal, .bottom], 32)
    }

    private func emptyText(_ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: AppSpacing.sm) {
            Text(AppStrings.EmptyState.dropTitle)
                .font(.title.bold())
                .foregroundColor(AppColors.ink)
            Text(AppStrings.EmptyState.dropSubtitle)
                .font(AppFonts.body)
                .foregroundColor(AppColors.inkSecondary)
                .padding(.bottom, AppSpacing.sm)
            AppPrimaryButton(title: AppStrings.PDFList.importPDFs, icon: AppImages.plus, isFullWidth: false,
                             action: controller.startImport)
            AppTextButton(title: AppStrings.EmptyState.restore) { controller.path = [.backup] }
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .frame(width: 340, alignment: Alignment(horizontal: alignment, vertical: .center))
    }
}

// MARK: - Sidebar

private struct LibrarySidebar: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel
    let onHide: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(AppStrings.Splash.appName)
                    .font(.title3.bold())
                    .foregroundColor(AppColors.ink)
                Spacer()
                Button(action: onHide) {
                    Image(systemName: AppImages.sidebar)
                        .font(AppFonts.iconMedium)
                        .foregroundColor(AppColors.inkSecondary)
                        .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut("s", modifiers: [.command, .control])
                .accessibilityLabel(AppStrings.PDFList.hideSidebar)
            }
            .padding(.leading, AppSpacing.xl)
            .padding(.trailing, AppSpacing.xs)
            .padding(.top, AppSpacing.md)
            .padding(.bottom, AppSpacing.sm)

            ScrollView {
                VStack(spacing: 2) {
                    collection(.all, count: library.allPdfModels.count)
                    collection(.favorite, count: library.allPdfModels.filter(\.isFavorite).count)
                    collection(.recent)

                    HStack {
                        Text(AppStrings.Folders.title)
                            .font(AppFonts.sectionTitle)
                            .foregroundColor(AppColors.inkSecondary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button(action: controller.startNewFolder) {
                            Image(systemName: AppImages.plus)
                                .font(AppFonts.iconSmall)
                                .foregroundColor(AppColors.inkSecondary)
                                .frame(width: AppSpacing.iconButtonSize, height: AppSpacing.iconButtonSize)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut("n", modifiers: [.command, .shift])
                        .accessibilityLabel(AppStrings.Folders.newFolderTitle)
                    }
                    .padding(.leading, AppSpacing.sm)
                    .padding(.top, AppSpacing.md)

                    ForEach(library.folders) { folder in
                        FolderRow(controller: controller, library: library, folder: folder,
                                  isSelected: controller.path.isEmpty && library.currentSelection == .folder(folder))
                    }
                }
                .padding(.horizontal, AppSpacing.sm)
            }

            VStack(spacing: 2) {
                destination(.backup, title: AppStrings.Cloud.backupTitle, icon: AppImages.cloud)
                destination(.settings, title: AppStrings.Settings.title, icon: AppImages.settings)
            }
            .padding(AppSpacing.sm)
        }
        .frame(width: 264)
        .background(AppColors.sidebar.ignoresSafeArea())
    }

    private func collection(_ selection: PDFListSelection, count: Int? = nil) -> some View {
        SidebarRow(title: selection.title, icon: selection.iconName, count: count,
                   isSelected: controller.path.isEmpty && library.currentSelection == selection) {
            controller.show(selection)
        }
    }

    private func destination(_ destination: LibraryController.Destination, title: String, icon: String) -> some View {
        SidebarRow(title: title, icon: icon, isSelected: controller.path.last == destination) {
            controller.path = [destination]
        }
    }
}

/// A folder in the sidebar. Drop covers on it to move them there.
private struct FolderRow: View {
    let controller: LibraryController
    let library: PDFListViewModel
    let folder: FolderModelData
    let isSelected: Bool

    @State private var isTargeted = false

    var body: some View {
        SidebarRow(title: folder.title, icon: AppImages.folder, count: library.documents(in: folder).count,
                   isSelected: isSelected || isTargeted) {
            controller.show(.folder(folder))
        }
        .contextMenu { FolderMenu(controller: controller, folder: folder) }
        .onDrop(of: [DraggedDocument.type], isTargeted: $isTargeted) { providers in
            DraggedDocument.load(from: providers) { controller.moveDropped($0, to: folder) }
        }
    }
}

private struct SidebarRow: View {
    let title: String
    let icon: String
    var count: Int?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            AppHaptics.selection()
            action()
        } label: {
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 24)
                    .foregroundColor(isSelected ? AppColors.accentText : AppColors.inkSecondary)
                Text(title)
                    .font(isSelected ? AppFonts.headline : AppFonts.body)
                    .foregroundColor(isSelected ? AppColors.accentText : AppColors.ink)
                    .lineLimit(1)
                Spacer(minLength: AppSpacing.xs)
                if let count {
                    Text(count.formatted())
                        .font(AppFonts.subheadline.monospacedDigit())
                        .foregroundColor(isSelected ? AppColors.accentText : AppColors.inkSecondary)
                }
            }
            .padding(.horizontal, AppSpacing.sm)
            .frame(minHeight: AppSpacing.iconButtonSize)
            .background(isSelected ? AppColors.accentText.opacity(0.13) : .clear,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
