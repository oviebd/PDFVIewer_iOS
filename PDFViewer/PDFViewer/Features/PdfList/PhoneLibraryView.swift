//
//  PhoneLibraryView.swift
//  PDFViewer
//
//  iPhone library: covers in the middle, search and import within thumb reach.
//

import SwiftUI

struct PhoneLibraryView: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel

    @AppStorage(LibraryLayoutMode.storageKey) private var layoutMode = LibraryLayoutMode.grid
    @FocusState private var isSearching: Bool

    private var openFolder: FolderModelData? {
        if case .folder(let folder) = library.currentSelection { folder } else { nil }
    }

    private var isEmpty: Bool { !library.isLoading && library.allPdfModels.isEmpty }

    var body: some View {
        NavigationStack(path: $controller.path) {
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.top, AppSpacing.xs)
                    .padding(.bottom, AppSpacing.sm)

                if isEmpty {
                    empty
                } else {
                    LibraryContentView(controller: controller, library: library, layoutMode: layoutMode, isPad: false) {
                        if !library.isMultiSelectMode, openFolder == nil {
                            CollectionTabs(controller: controller, library: library)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
            .animation(AppAnimations.smoothSpring, value: library.isMultiSelectMode)
            .gesture(EdgeSwipe(isEnabled: openFolder != nil && !library.isMultiSelectMode, action: closeFolder))
            .appScreenBackground()
            .hiddenNavigationChrome()
            .onDrop(of: [.pdf], isTargeted: nil, perform: controller.importDropped)
            .navigationDestination(for: LibraryController.Destination.self) { destination in
                switch destination {
                case .settings: SettingsView(controller: controller, library: library)
                case .backup: CloudBrowseView(controller: controller, cloud: controller.cloud, library: library)
                }
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        if library.isMultiSelectMode {
            LibrarySelectionHeader(library: library)
        } else if let openFolder {
            VStack(alignment: .leading, spacing: AppSpacing.md) {
                HStack {
                    ControlButton(systemName: AppImages.back, accessibilityLabel: AppStrings.Viewer.back, action: closeFolder)
                    Spacer()
                    HStack(spacing: 0) {
                        LibraryOptionsMenu(controller: controller, library: library, layoutMode: $layoutMode) {
                            icon(AppImages.viewOptions)
                        }
                        Menu { FolderMenu(controller: controller, folder: openFolder, isOpen: true) } label: { icon(AppImages.menuDots) }
                            .accessibilityLabel(AppStrings.Folders.options)
                    }
                    .floatingChrome()
                }
                FolderTitle(title: openFolder.title, pdfs: library.documents(in: openFolder))
            }
        } else {
            HStack {
                Text(AppStrings.Navigation.library)
                    .font(AppFonts.screenTitle)
                    .foregroundColor(AppColors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                HStack(spacing: 0) {
                    if !isEmpty {
                        LibraryOptionsMenu(controller: controller, library: library, layoutMode: $layoutMode) {
                            icon(AppImages.viewOptions)
                        }
                    }
                    Button { controller.path = [.settings] } label: { icon(AppImages.settings) }
                        .accessibilityLabel(AppStrings.Settings.title)
                }
                .floatingChrome()
            }
        }
    }

    private func closeFolder() {
        isSearching = false
        withAnimation(AppAnimations.smoothSpring) { controller.closeFolder() }
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(AppFonts.iconMedium)
            .foregroundColor(AppColors.ink)
            .frame(width: AppSpacing.barHeight, height: AppSpacing.iconButtonSize)
            .contentShape(Rectangle())
    }

    @ViewBuilder
    private var bottomBar: some View {
        Group {
            if library.isMultiSelectMode {
                LibrarySelectionBar(controller: controller, library: library)
            } else if !isEmpty {
                HStack(spacing: AppSpacing.sm) {
                    LibrarySearchField(text: $library.searchText, isFocused: $isSearching,
                                       prompt: library.currentSelection.searchPrompt)
                    Button(action: controller.startImport) {
                        Image(systemName: AppImages.plus)
                            .font(AppFonts.iconLarge.weight(.semibold))
                            .foregroundColor(AppColors.onPrimary)
                            .frame(width: AppSpacing.barHeight, height: AppSpacing.barHeight)
                            .background(AppColors.accent, in: Circle())
                            .appShadowMedium()
                    }
                    .buttonStyle(AppPressableStyle())
                    .accessibilityLabel(AppStrings.PDFList.importPDFs)
                }
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.xs)
    }

    private var empty: some View {
        ScrollView {
            VStack(spacing: AppSpacing.sm) {
                PaperStack().padding(.bottom, AppSpacing.xl)
                Text(AppStrings.EmptyState.title)
                    .font(.title2.bold())
                    .foregroundColor(AppColors.ink)
                Text(AppStrings.EmptyState.subtitle)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.inkSecondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, AppSpacing.xxxl)
            .padding(.vertical, AppSpacing.xxxl)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: AppSpacing.xs) {
                AppPrimaryButton(title: AppStrings.PDFList.importPDFs, icon: AppImages.plus, action: controller.startImport)
                AppTextButton(title: AppStrings.EmptyState.restore) { controller.path = [.backup] }
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.top, AppSpacing.xs)
            .background(AppColors.ground.ignoresSafeArea())
        }
    }
}
