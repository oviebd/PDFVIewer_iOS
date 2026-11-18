//
//  AppRootView.swift
//  PDFViewer
//
//  Adaptive root container: split view on iPad, stack navigation on iPhone.
//

import SwiftUI

struct AppRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @StateObject private var viewModel: PDFListViewModel
    @StateObject private var subscriptionVM: SubscriptionPlanViewModel
    @StateObject private var cloudSyncVM: CloudSyncViewModel

    init() {
        let viewModels = LibraryScreenFactory.makeViewModels()
        _viewModel = StateObject(wrappedValue: viewModels.0)
        _subscriptionVM = StateObject(wrappedValue: viewModels.1)
        _cloudSyncVM = StateObject(wrappedValue: viewModels.2)
    }

    var body: some View {
        Group {
            if DeviceLayout.isRegularWidth(horizontalSizeClass) {
                PadLibrarySplitView(
                    viewModel: viewModel,
                    subscriptionVM: subscriptionVM,
                    cloudSyncVM: cloudSyncVM
                )
            } else {
                PhoneLibraryView(
                    viewModel: viewModel,
                    subscriptionVM: subscriptionVM,
                    cloudSyncVM: cloudSyncVM
                )
            }
        }
    }
}

#Preview("Phone") {
    AppRootView()
}
