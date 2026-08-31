//
//  CloudBrowseView.swift
//  PDFViewer
//
//  Step 5 — Browse PDFs backed up to iCloud and import them locally.
//  Handles premium / signed-out / loading / empty / populated states.
//  Pushed inside the existing navigation stack (from Settings), so it does
//  not create its own NavigationStack.
//

import SwiftUI

struct CloudBrowseView: View {
    @StateObject private var viewModel: CloudSyncViewModel
    @State private var showPaywall = false

    init(viewModel: CloudSyncViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    /// App entry point — builds its own cloud stack.
    init() {
        _viewModel = StateObject(wrappedValue: CloudSyncViewModel(coordinator: .makeDefault()))
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            content
            toastOverlay
        }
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
            infoState(
                icon: AppImages.cloudSlash,
                title: AppStrings.Cloud.signedOutTitle,
                subtitle: AppStrings.Cloud.signedOutSubtitle
            )
        } else if viewModel.isLoading && viewModel.remoteItems.isEmpty {
            loadingState
        } else if let error = viewModel.errorMessage, viewModel.remoteItems.isEmpty {
            errorState(error)
        } else if viewModel.remoteItems.isEmpty {
            infoState(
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
                .listRowInsets(EdgeInsets(top: AppSpacing.xs, leading: AppSpacing.md, bottom: AppSpacing.xs, trailing: AppSpacing.md))
                .listRowBackground(AppColors.background)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppColors.background)
        .refreshable { viewModel.refresh() }
    }

    // MARK: - States

    private var premiumState: some View {
        VStack(spacing: AppSpacing.lg) {
            iconCircle(AppImages.cloud)
            Text(AppStrings.Cloud.premiumTitle)
                .font(AppFonts.title2)
                .fontWeight(.semibold)
                .foregroundColor(AppColors.textPrimary)
                .multilineTextAlignment(.center)
            Text(AppStrings.Cloud.premiumSubtitle)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                showPaywall = true
            } label: {
                Text(AppStrings.Cloud.premiumUpgrade)
                    .font(AppFonts.headline)
                    .foregroundColor(AppColors.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: AppSpacing.buttonHeight)
                    .background(
                        LinearGradient(colors: AppColors.premiumGradient, startPoint: .leading, endPoint: .trailing)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, AppSpacing.xs)
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func infoState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: AppSpacing.md) {
            iconCircle(icon)
            Text(title)
                .font(AppFonts.title2)
                .fontWeight(.semibold)
                .foregroundColor(AppColors.textPrimary)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loadingState: some View {
        VStack(spacing: AppSpacing.md) {
            ProgressView()
            Text(AppStrings.Cloud.loading)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorState(_ message: String) -> some View {
        VStack(spacing: AppSpacing.md) {
            iconCircle(AppImages.cloudSlash)
            Text(message)
                .font(AppFonts.subheadline)
                .foregroundColor(AppColors.textSecondary)
                .multilineTextAlignment(.center)
            Button(AppStrings.Cloud.retry) { viewModel.refresh() }
                .font(AppFonts.headline)
                .foregroundColor(AppColors.primary)
        }
        .padding(AppSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func iconCircle(_ icon: String) -> some View {
        ZStack {
            Circle()
                .fill(AppColors.iconBadgeBackground)
                .frame(width: 88, height: 88)
            Image(systemName: icon)
                .font(.system(size: 40, weight: .semibold))
                .foregroundColor(AppColors.primary)
        }
    }

    @ViewBuilder
    private var toastOverlay: some View {
        if let message = viewModel.toastMessage {
            VStack {
                Spacer()
                Text(message)
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.md)
                    .padding(.vertical, AppSpacing.sm)
                    .background(
                        Capsule()
                            .fill(AppColors.toastBackground)
                            .shadow(radius: AppSpacing.shadowRadiusLight)
                    )
                    .padding(.bottom, AppSpacing.xxxl)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            .frame(maxWidth: .infinity)
            .animation(.spring(), value: viewModel.toastMessage)
            .zIndex(100)
        }
    }
}

// MARK: - Row

private struct CloudBrowseRow: View {
    let item: RemotePDFItem
    let isImported: Bool
    let isInFlight: Bool
    let onImport: () -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            thumbnail

            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(item.title)
                    .font(AppFonts.headline)
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)

                HStack(spacing: AppSpacing.xxs) {
                    Text(AppStrings.PDFInfo.pageCount(item.pageCount))
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.textSecondary)
                    if let size = formattedSize {
                        Text("•").foregroundColor(AppColors.textTertiary)
                        Text(size)
                            .font(AppFonts.subheadline)
                            .foregroundColor(AppColors.textSecondary)
                    }
                }

                if item.hasAnnotations {
                    Text("Includes annotations")
                        .font(AppFonts.caption)
                        .foregroundColor(AppColors.textTertiary)
                }
            }

            Spacer()

            trailingControl
        }
        .padding(.vertical, AppSpacing.xs)
        .contentShape(Rectangle())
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
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD))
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
            Button(action: onImport) {
                Label(AppStrings.Cloud.importAction, systemImage: AppImages.cloudDownload)
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.primary)
            }
            .buttonStyle(.plain)
        }
    }

    private var formattedSize: String? {
        guard let bytes = item.fileSizeBytes, bytes > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

// MARK: - App wiring

extension CloudSyncCoordinator {
    /// Builds a coordinator backed by the app's Core Data store and the real
    /// iCloud container. Mirrors how `PDFListView` constructs its stack.
    @MainActor
    static func makeDefault() -> CloudSyncCoordinator {
        let store = try! PDFLocalDataStore()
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
