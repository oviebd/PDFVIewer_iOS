//
//  PDFViewerApp.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 25/3/25.
//

import SwiftUI
import RevenueCat


@main
struct PDFViewerApp: App {
    @StateObject private var drawingToolManager = DrawingToolManager()
    @StateObject private var appTheme = AppTheme.shared
    @State private var showSplash = true

    init() {
        #if DEBUG
        Purchases.logLevel = .debug
        #endif
        Purchases.configure(withAPIKey: RevenueCatConfig.apiKey)
        SolidChrome.configureAppearance()
        PDFLocalDataStore.shared.clearOldAIIndex()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                PDFListView()
                    .environmentObject(drawingToolManager)
                    .environmentObject(appTheme)

                if showSplash {
                    SplashView {
                        withAnimation(AppAnimations.easeNormal) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            .preferredColorScheme(showSplash || appTheme.isReadingAtNight ? .dark : appTheme.preferredColorScheme)
            .onChange(of: appTheme.themePreference) {
                SolidChrome.configureAppearance()
            }
        }
    }
}
