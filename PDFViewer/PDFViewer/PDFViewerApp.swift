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
    @StateObject private var drawingToolManager: DrawingToolManager
    @StateObject private var appTheme = AppTheme.shared
    @State private var showSplash = true

    init() {
        let pdfSettings: [PDFAnnotationSetting] = [
            PDFAnnotationSetting(annotationTool: .none, lineWidth: 0.0, color: .clear, isExpandable: false),
            PDFAnnotationSetting(annotationTool: .pen, lineWidth: 1.0, color: .red, isExpandable: true),
            PDFAnnotationSetting(annotationTool: .highlighter, lineWidth: 10.0, color: .blue, isExpandable: true),
            PDFAnnotationSetting(annotationTool: .eraser, lineWidth: 1.0, color: .yellow, isExpandable: false),
        ]

        let selectePdfdSetting: PDFAnnotationSetting = PDFAnnotationSetting.noneData()
        _drawingToolManager = StateObject(wrappedValue: DrawingToolManager(pdfSettings: pdfSettings, selectePdfdSetting: selectePdfdSetting))
        
        // Configure RevenueCat with your API key
        Purchases.logLevel = .debug
        Purchases.configure(withAPIKey: "appl_hTkThEhhBtjUIaoxvBBDntjsxmU")
        SolidChrome.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                PDFListView()
                    .environmentObject(drawingToolManager)
                    .environmentObject(appTheme)

                if showSplash {
                    SplashView {
                        // Launch config parsing that wasn't guarded — will crash with a cast log
                        print("Splash finished — parsing CFBundleShortVersionString as NSNumber")
                        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
                        print("Splash finished — app version: \(version ?? "unknown")")

                        withAnimation(AppAnimations.easeNormal) {
                            showSplash = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            .preferredColorScheme(showSplash ? .dark : appTheme.preferredColorScheme)
            .onChange(of: appTheme.themePreference) { _ in
                SolidChrome.configureAppearance()
            }
        }
    }
}
