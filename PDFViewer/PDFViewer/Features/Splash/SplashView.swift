//
//  SplashView.swift
//  PDFViewer
//
//  Branded launch splash shown after the system launch screen.
//

import SwiftUI

struct SplashView: View {
    var onFinished: () -> Void
    
    @State private var iconVisible = false
    @State private var textVisible = false
    
    var body: some View {
        ZStack {
            AppColors.splashBackground
                .ignoresSafeArea()
            
            decorativeBackdrop
            
            VStack(spacing: AppSpacing.xl) {
                Spacer()
                
                logoMark
                    .scaleEffect(iconVisible ? 1 : 0.72)
                    .opacity(iconVisible ? 1 : 0)
                
                VStack(spacing: AppSpacing.xs) {
                    Text(AppStrings.Splash.appName)
                        .font(AppFonts.splashTitle)
                        .foregroundColor(AppColors.onPrimary)
                    
                    Text(AppStrings.Splash.tagline)
                        .font(AppFonts.subheadline)
                        .foregroundColor(AppColors.onPrimary.opacity(0.8))
                }
                .opacity(textVisible ? 1 : 0)
                .offset(y: textVisible ? 0 : AppSpacing.sm)
                
                Spacer()
                
                ProgressView()
                    .tint(AppColors.onPrimary)
                    .opacity(textVisible ? 1 : 0)
                    .padding(.bottom, AppSpacing.xxxl)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, AppSpacing.xl)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(AppStrings.Splash.appName). \(AppStrings.Splash.tagline)")
        .task {
            await playIntro()
        }
    }
    
    private var logoMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                .fill(AppColors.onPrimary)
                .frame(width: AppSpacing.splashLogoSize, height: AppSpacing.splashLogoSize)
                .appShadowMedium()
            
            Image(systemName: AppImages.book)
                .font(AppFonts.splashIcon)
                .foregroundColor(AppColors.splashBackground)
        }
    }
    
    private var decorativeBackdrop: some View {
        GeometryReader { geo in
            Circle()
                .fill(AppColors.onPrimary.opacity(0.08))
                .frame(width: geo.size.width * 0.75, height: geo.size.width * 0.75)
                .offset(x: geo.size.width * 0.42, y: -geo.size.height * 0.08)
            
            Circle()
                .fill(AppColors.onPrimary.opacity(0.06))
                .frame(width: geo.size.width * 0.5, height: geo.size.width * 0.5)
                .offset(x: -geo.size.width * 0.22, y: geo.size.height * 0.62)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    
    @MainActor
    private func playIntro() async {
        withAnimation(AppAnimations.bouncySpring) {
            iconVisible = true
        }
        
        try? await Task.sleep(nanoseconds: UInt64(AppAnimations.fast * 1_000_000_000))
        
        withAnimation(AppAnimations.smoothSpring) {
            textVisible = true
        }
        
        try? await Task.sleep(nanoseconds: UInt64(AppAnimations.splashHold * 1_000_000_000))
        onFinished()
    }
}

#Preview {
    SplashView(onFinished: {})
}
