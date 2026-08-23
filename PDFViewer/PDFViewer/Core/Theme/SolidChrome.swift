//
//  SolidChrome.swift
//  PDFViewer
//
//  Opaque UI chrome helpers — avoids iOS 26 Liquid Glass and legacy blur/material layers.
//

import SwiftUI
import UIKit

enum SolidChrome {
    static func configureAppearance() {
        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = UIColor.systemBackground
        navigationAppearance.shadowColor = UIColor.separator

        let navigationBar = UINavigationBar.appearance()
        navigationBar.isTranslucent = false
        navigationBar.standardAppearance = navigationAppearance
        navigationBar.scrollEdgeAppearance = navigationAppearance
        navigationBar.compactAppearance = navigationAppearance

        let searchAppearance = UISearchBar.appearance()
        searchAppearance.searchBarStyle = .minimal
        searchAppearance.backgroundImage = UIImage()
        searchAppearance.scopeBarBackgroundImage = UIImage()
    }
}

extension View {
    /// Applies opaque navigation/search chrome without system glass layers.
    func solidNavigationChrome() -> some View {
        toolbarBackground(AppColors.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }

    /// Prevents SwiftUI from adding default glass button chrome on iOS 26+.
    func solidButtonChrome() -> some View {
        buttonStyle(.plain)
    }
}

struct SolidIconButton: View {
    let systemName: String
    var size: CGFloat = 44
    var iconSize: Font = AppFonts.iconMedium
    var backgroundColor: Color = AppColors.surfaceLight
    var foregroundColor: Color = AppColors.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(iconSize)
                .foregroundColor(foregroundColor)
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(backgroundColor)
                )
        }
        .buttonStyle(.plain)
    }
}

struct SolidCircleButton<Label: View>: View {
    var size: CGFloat = 44
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: action) {
            label()
                .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
    }
}
