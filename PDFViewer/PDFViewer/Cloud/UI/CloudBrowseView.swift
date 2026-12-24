//
//  CloudBrowseView.swift
//  PDFViewer
//
//  What is backed up to iCloud, and getting it back onto this device.
//

import SwiftUI

struct CloudBrowseView: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var cloud: CloudSyncViewModel
    @ObservedObject var library: PDFListViewModel

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        content
            .appScreenBackground()
            .navigationTitle(AppStrings.Cloud.backupTitle)
            .navigationBarTitleDisplayMode(.large)
            .onAppear(perform: cloud.refresh)
            // Premium was just bought, or a backup just finished.
            .onChange(of: cloud.isPremium) { cloud.refresh() }
            .onReceive(NotificationCenter.default.publisher(for: .pdfLibraryDidChange)) { _ in cloud.refresh() }
    }

    @ViewBuilder
    private var content: some View {
        if !cloud.isPremium {
            message(AppImages.cloud, AppStrings.Cloud.premiumTitle, AppStrings.Cloud.premiumSubtitle, AppStrings.Premium.see) {
                controller.plan.isShowingPaywall = true
            }
        } else if !cloud.isAvailable {
            message(AppImages.cloudSlash, AppStrings.Cloud.signedOutTitle, AppStrings.Cloud.signedOutSubtitle,
                    AppStrings.Cloud.retry, cloud.refresh)
        } else if cloud.remoteItems.isEmpty, cloud.isLoading {
            AppLoadingState(message: AppStrings.Cloud.loading)
        } else if cloud.remoteItems.isEmpty, let error = cloud.errorMessage {
            message(AppImages.cloudSlash, AppStrings.Cloud.failedTitle, error, AppStrings.Cloud.retry, cloud.refresh)
        } else if cloud.remoteItems.isEmpty {
            message(AppImages.cloud, AppStrings.Cloud.emptyTitle, AppStrings.Cloud.emptySubtitle,
                    library.allPdfModels.isEmpty ? nil : AppStrings.Cloud.choose, controller.chooseBackups)
        } else {
            backups
        }
    }

    private func message(_ icon: String, _ title: String, _ text: String, _ button: String?, _ action: @escaping () -> Void) -> some View {
        ScrollView {
            AppEmptyState(icon: icon, title: title, subtitle: text, actionTitle: button, action: action)
                .frame(maxWidth: AppSpacing.modalMaxWidth)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .refreshable { cloud.refresh() }
    }

    private var backups: some View {
        ScrollView {
            VStack(spacing: AppSpacing.xl) {
                status
                AppSettingsSection(title: AppStrings.Cloud.backedUp) {
                    LazyVStack(spacing: 0) {
                        ForEach(cloud.remoteItems) { item in
                            BackupRow(item: item, isHere: cloud.isImported(item), isWorking: cloud.isInFlight(item)) {
                                cloud.importItem(item)
                            }
                            if item.id != cloud.remoteItems.last?.id { AppRowDivider() }
                        }
                    }
                }
            }
            .frame(maxWidth: AppSpacing.contentMaxWidth)
            .padding(.horizontal, AppSpacing.pageMargin(isPad: DeviceLayout.isPad(horizontalSizeClass, verticalSizeClass)))
            .padding(.top, AppSpacing.xs)
            .padding(.bottom, AppSpacing.xxxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .refreshable { cloud.refresh() }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: AppImages.cloud)
                    .font(AppFonts.iconMedium)
                    .foregroundColor(AppColors.accentText)
                    .frame(width: 46, height: 46)
                    .background(AppColors.accentSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(AppStrings.Cloud.inCloud(cloud.remoteItems.count)).font(AppFonts.headline).foregroundColor(AppColors.ink)
                    Text(AppStrings.Cloud.savedWithMarkup).font(AppFonts.subheadline).foregroundColor(AppColors.inkSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            if !library.allPdfModels.isEmpty {
                AppPrimaryButton(title: AppStrings.Cloud.choose, action: controller.chooseBackups)
            }
        }
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appGroupBackground()
    }
}

private struct BackupRow: View {
    let item: RemotePDFItem
    let isHere: Bool
    let isWorking: Bool
    let onImport: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    private let isPad = UIDevice.current.userInterfaceIdiom == .pad

    private var details: String {
        var parts = [AppStrings.PDFInfo.pageCount(item.pageCount)]
        if let bytes = item.fileSizeBytes, bytes > 0 { parts.append(bytes.formatted(.byteCount(style: .file))) }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AppSpacing.xs) { text; state }.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: AppSpacing.md) { cover; text; Spacer(minLength: 0); state }
            }
        }
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.sm)
    }

    private var cover: some View {
        AppColors.fill
            .overlay {
                if let image = item.thumbnail {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: AppImages.document).foregroundColor(AppColors.placeholder)
                }
            }
            .frame(width: 44, height: 58)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
            .accessibilityHidden(true)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title).font(AppFonts.documentTitle).foregroundColor(AppColors.ink).lineLimit(2)
            Text(details).font(AppFonts.metadata).foregroundColor(AppColors.inkSecondary)
            if item.hasAnnotations {
                Text(AppStrings.Cloud.includesMarkup).font(AppFonts.metadata).foregroundColor(AppColors.inkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var state: some View {
        if isWorking {
            ProgressView().frame(minWidth: 60)
        } else if isHere {
            Text(AppStrings.Cloud.onThisDevice(isPad: isPad))
                .font(AppFonts.footnote)
                .foregroundColor(AppColors.inkSecondary)
                .fixedSize()
        } else {
            Button {
                AppHaptics.light()
                onImport()
            } label: {
                Text(AppStrings.Cloud.importAction)
                    .font(AppFonts.documentTitle)
                    .foregroundColor(AppColors.accentText)
                    .padding(.horizontal, AppSpacing.md)
                    .frame(minHeight: AppSpacing.iconButtonSize)
                    .background(AppColors.accentSoft, in: Capsule())
                    .fixedSize()
            }
            .buttonStyle(AppPressableStyle())
            .accessibilityLabel(AppStrings.Cloud.importLabel(item.title))
        }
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
