//
//  CloudBrowseView.swift
//  PDFViewer
//
//  Step 5 — Browse PDFs backed up to iCloud and import them locally.
//

import SwiftUI

struct CloudBrowseView: View {
    @StateObject private var viewModel: CloudSyncViewModel
    @State private var showPaywall = false

    init(viewModel: CloudSyncViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    init() {
        _viewModel = StateObject(wrappedValue: CloudSyncViewModel(coordinator: .makeDefault()))
    }

    var body: some View {
        ZStack {
            content
                .readableContentWidth()
                .frame(maxWidth: .infinity)
        }
        .appScreenBackground()
        .appToast(message: viewModel.toastMessage)
        .navigationTitle(AppStrings.Cloud.browseTitle)
        .navigationBarTitleDisplayMode(.inline)
        .solidNavigationChrome()
        .toolbar {
            if viewModel.isPremium && viewModel.isAvailable {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.refresh()
                    } label: {
                        Image(systemName: AppImages.restore)
                    }
                    .disabled(viewModel.isLoading)
                }
            }
        }
        .onAppear { viewModel.refresh() }
        .fullScreenCover(isPresented: $showPaywall) { PlanPage() }
    }

    @ViewBuilder
    private var content: some View {
        if !viewModel.isPremium {
            premiumState
        } else if !viewModel.isAvailable {
            AppEmptyState(
                icon: AppImages.cloudSlash,
                title: AppStrings.Cloud.signedOutTitle,
                subtitle: AppStrings.Cloud.signedOutSubtitle
            )
        } else if viewModel.isLoading && viewModel.remoteItems.isEmpty {
            AppLoadingState(message: AppStrings.Cloud.loading)
        } else if let error = viewModel.errorMessage, viewModel.remoteItems.isEmpty {
            errorState(error)
        } else if viewModel.remoteItems.isEmpty {
            AppEmptyState(
                icon: AppImages.cloud,
                title: AppStrings.Cloud.emptyTitle,
                subtitle: AppStrings.Cloud.emptySubtitle
            )
        } else {
            list
        }
    }

    private var list: some View {
        List {
            ForEach(viewModel.remoteItems) { item in
                CloudBrowseRow(
                    item: item,
                    isImported: viewModel.isImported(item),
                    isInFlight: viewModel.isInFlight(item),
                    onImport: { viewModel.importItem(item) }
                )
                .listRowInsets(EdgeInsets(
                    top: AppSpacing.xxs,
                    leading: AppSpacing.listCardInset,
                    bottom: AppSpacing.xxs,
                    trailing: AppSpacing.listCardInset
                ))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { viewModel.refresh() }
    }

    private var premiumState: some View {
        AppEmptyState(
            icon: AppImages.cloud,
            title: AppStrings.Cloud.premiumTitle,
            subtitle: AppStrings.Cloud.premiumSubtitle,
            actionTitle: AppStrings.Cloud.premiumUpgrade
        ) {
            showPaywall = true
        }
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: AppSpacing.lg) {
            AppEmptyState(
                icon: AppImages.cloudSlash,
                title: message,
                subtitle: ""
            )
            AppSecondaryButton(title: AppStrings.Cloud.retry, isFullWidth: false) {
                viewModel.refresh()
            }
        }
    }
}

// MARK: - Row

private struct CloudBrowseRow: View {
    let item: RemotePDFItem
    let isImported: Bool
    let isInFlight: Bool
    let onImport: () -> Void

    @State private var isPressed = false

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            thumbnail

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(item.title)
                    .cardTitleStyle()
                    .lineLimit(1)

                HStack(spacing: AppSpacing.xxs) {
                    Text(AppStrings.PDFInfo.pageCount(item.pageCount))
                        .font(AppFonts.metadata)
                        .foregroundColor(AppColors.textSecondary)
                    if let size = formattedSize {
                        Text("•").foregroundColor(AppColors.textTertiary)
                        Text(size)
                            .font(AppFonts.metadata)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }

                if item.hasAnnotations {
                    Text(AppStrings.Cloud.includesAnnotations)
                        .captionStyle()
                }
            }

            Spacer()

            trailingControl
        }
        .padding(AppSpacing.sm)
        .background(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .fill(AppColors.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                .stroke(AppColors.separator.opacity(0.3), lineWidth: AppSpacing.borderThin)
        )
        .appShadowLight()
        .scaleEffect(isPressed ? 0.98 : 1.0)
        .animation(AppAnimations.quickSpring, value: isPressed)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in isPressed = false }
        )
    }

    private var thumbnail: some View {
        ZStack {
            if let image = item.thumbnail {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(colors: AppColors.thumbnailGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: AppImages.document)
                        .font(AppFonts.iconLarge)
                        .foregroundColor(AppColors.placeholder)
                }
            }
        }
        .frame(width: AppSpacing.thumbnailWidth, height: AppSpacing.thumbnailHeight)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous))
    }

    @ViewBuilder
    private var trailingControl: some View {
        if isInFlight {
            ProgressView()
        } else if isImported {
            Label(AppStrings.Cloud.imported, systemImage: AppImages.cloudDone)
                .font(AppFonts.caption)
                .foregroundColor(AppColors.success)
                .labelStyle(.titleAndIcon)
        } else {
            Button(action: {
                AppHaptics.light()
                onImport()
            }) {
                Label(AppStrings.Cloud.importAction, systemImage: AppImages.cloudDownload)
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.primary)
            }
            .buttonStyle(AppPressableStyle())
        }
    }

    private var formattedSize: String? {
        guard let bytes = item.fileSizeBytes, bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

extension CloudSyncCoordinator {
    @MainActor
    static func makeDefault() -> CloudSyncCoordinator {
        let store = PDFLocalDataStore.shared
        let repository = PDFLocalRepositoryImpl(store: store)
        let cloudRepository = CloudPDFRepository(documentsURLProvider: {
            CloudAvailabilityService.shared.currentDocumentsURL()
        })
        return CloudSyncCoordinator(
            cloudRepository: cloudRepository,
            localRepository: repository,
            metadataStore: store
        )
    }
}
