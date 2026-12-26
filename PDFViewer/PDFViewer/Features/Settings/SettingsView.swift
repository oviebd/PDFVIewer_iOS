//
//  SettingsView.swift
//  PDFViewer
//
//  Plan, appearance, reading defaults and account. Two columns when there is room.
//

import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: LibraryController
    @ObservedObject var library: PDFListViewModel

    @EnvironmentObject private var appTheme: AppTheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @StateObject private var viewModel = SettingsViewModel()
    @State private var pageColor = ReadingMode.saved
    @AppStorage(PDFViewerViewModel.turnsPagesKey) private var turnsPages = false
    @AppStorage(MarkupInput.storageKey) private var markupInput = MarkupInput.automatic
    @AppStorage(CloudModel.key) private var usesCloudModel = false
    @State private var width: CGFloat = 0

    private let askStatus = AIAvailabilityService().currentStatus()
    private let isPad = UIDevice.current.userInterfaceIdiom == .pad

    private var hasTwoColumns: Bool { width >= 760 && !typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            Group {
                if hasTwoColumns {
                    HStack(alignment: .top, spacing: AppSpacing.xl) {
                        VStack(spacing: AppSpacing.xl) { plan; account; ask; version }
                        VStack(spacing: AppSpacing.xl) { appearance; pageColors; reading }
                    }
                } else {
                    VStack(spacing: AppSpacing.xl) { plan; appearance; pageColors; reading; account; ask; version }
                        .frame(maxWidth: AppSpacing.contentMaxWidth)
                }
            }
            .padding(.horizontal, AppSpacing.pageMargin(isPad: DeviceLayout.isPad(horizontalSizeClass, verticalSizeClass)))
            .padding(.top, AppSpacing.xs)
            .padding(.bottom, AppSpacing.xxxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .appScreenBackground()
        .navigationTitle(AppStrings.Settings.title)
        .navigationBarTitleDisplayMode(.large)
        .alert(AppStrings.Settings.restorePurchases, isPresented: isShowingRestoreMessage, presenting: viewModel.restoreMessage) { _ in
            Button(AppStrings.Navigation.ok) {}
        } message: {
            Text($0)
        }
    }

    // MARK: - Sections

    private var plan: some View {
        PlanCard(isPremium: viewModel.isPremium, detail: viewModel.planDetail,
                 pdfs: library.allPdfModels.count, folders: library.folders.count) {
            controller.plan.isShowingPaywall = true
        }
    }

    private var appearance: some View {
        AppSettingsSection(title: AppStrings.Settings.appearance) {
            SettingsThemePicker(selection: $appTheme.themePreference).padding(AppSpacing.md)
        }
    }

    private var pageColors: some View {
        AppSettingsSection(title: AppStrings.Settings.pageColor) {
            PageColorPicker(selection: pageColor) { mode in
                pageColor = mode
                UserDefaultsHelper.shared.savedReadingMode = mode.rawValue
            }
            .padding(AppSpacing.md)
        }
    }

    private var reading: some View {
        AppSettingsSection(title: AppStrings.Settings.reading) {
            AppChoiceRow(title: AppStrings.Settings.pageTurning,
                         options: [(false, AppStrings.ReadingMode.scroll), (true, AppStrings.ReadingMode.turnPages)],
                         selection: $turnsPages)
            if isPad {
                AppRowDivider()
                AppChoiceRow(title: AppStrings.Settings.applePencil,
                             options: MarkupInput.allCases.map { ($0, $0.title) }, selection: $markupInput)
            }
        }
    }

    private var account: some View {
        AppSettingsSection(title: AppStrings.Settings.account) {
            AppActionRow(title: AppStrings.Cloud.backupTitle, value: viewModel.isPremium ? nil : AppStrings.Premium.name) {
                controller.path.append(.backup)
            }
            AppRowDivider()
            if viewModel.canManageSubscription {
                AppActionRow(title: AppStrings.Settings.manageSubscription, action: viewModel.manageSubscription)
                AppRowDivider()
            }
            AppActionRow(title: AppStrings.Settings.restorePurchases, isLoading: viewModel.isRestoring,
                         action: viewModel.restorePurchases)
        }
    }

    /// Ask is left out of the reader on some devices. This is where that is explained.
    @ViewBuilder
    private var ask: some View {
        if !askStatus.isAvailable {
            AppSettingsSection(title: AppStrings.Settings.ask) {
                Text(AIAvailabilityService.userMessage(for: askStatus))
                    .font(AppFonts.subheadline)
                    .foregroundColor(AppColors.inkSecondary)
                    .padding(AppSpacing.md)
            }
        } else if CloudModel.isApproved {
            AppSettingsSection(title: AppStrings.Settings.ask) {
                Toggle(AppStrings.Settings.cloudModel, isOn: $usesCloudModel)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.ink)
                    .tint(AppColors.accent)
                    .padding(.horizontal, AppSpacing.md)
                    .frame(minHeight: 54)
                Text(AppStrings.Settings.cloudModelDetail)
                    .font(AppFonts.footnote)
                    .foregroundColor(AppColors.inkSecondary)
                    .padding([.horizontal, .bottom], AppSpacing.md)
            }
        }
    }

    private var version: some View {
        Text(AppStrings.Settings.version(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))
            .font(AppFonts.footnote)
            .foregroundColor(AppColors.inkSecondary)
    }

    private var isShowingRestoreMessage: Binding<Bool> {
        Binding(get: { viewModel.restoreMessage != nil }, set: { if !$0 { viewModel.restoreMessage = nil } })
    }
}

/// What you have, and how much of it is used.
private struct PlanCard: View {
    let isPremium: Bool
    let detail: String
    let pdfs: Int
    let folders: Int
    let onUpgrade: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(isPremium ? AppStrings.Settings.onPremium : AppStrings.Settings.onFree)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(detail).font(AppFonts.subheadline).opacity(0.85)
            }
            if !isPremium {
                usage(AppStrings.Settings.pdfs, pdfs, of: SubscriptionManager.freePDFs)
                usage(AppStrings.Settings.folders, folders, of: SubscriptionManager.freeFolders)
                Button(action: onUpgrade) {
                    Text(AppStrings.Premium.see)
                        .font(AppFonts.buttonLabel)
                        .foregroundColor(Color(lightHex: 0x383D94, darkHex: 0x2B2F6B))
                        .frame(maxWidth: .infinity, minHeight: AppSpacing.barHeight)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(AppPressableStyle())
                .padding(.top, AppSpacing.xxs)
            }
        }
        .foregroundColor(AppColors.onPrimary)
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.feature, in: RoundedRectangle(cornerRadius: AppSpacing.radiusFeature, style: .continuous))
    }

    private func usage(_ title: String, _ count: Int, of limit: Int) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(AppStrings.Settings.used(count, of: limit)).monospacedDigit()
            }
            .font(AppFonts.footnote.weight(.medium))
            Capsule()
                .fill(.white.opacity(0.25))
                .frame(height: 5)
                .overlay(alignment: .leading) {
                    GeometryReader { bar in
                        Capsule().fill(.white).frame(width: bar.size.width * min(1, Double(count) / Double(limit)))
                    }
                }
        }
        .accessibilityElement(children: .combine)
    }
}
