//
//  SplashView.swift
//  PDFViewer
//
//  The app icon's page for a moment after launch, while its ribbon drops in.
//

import SwiftUI

struct SplashView: View {
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        ZStack {
            AppColors.splashBackground.ignoresSafeArea()
            VStack(spacing: AppSpacing.xxl) {
                PaperSheet(ribbonLength: isShown || reduceMotion ? 78 : 8)
                    .frame(width: 134, height: 172)
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.2), radius: 16, y: 10)
                    .environment(\.colorScheme, .light)
                Text(AppStrings.Splash.appName)
                    .font(.title.bold())
                    .foregroundColor(AppColors.onPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppStrings.Splash.appName)
        .task {
            withAnimation(AppAnimations.bouncySpring) { isShown = true }
            try? await Task.sleep(for: .seconds(AppAnimations.splashHold))
            onFinished()
        }
    }
}

#Preview {
    SplashView(onFinished: {})
}
