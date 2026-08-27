//
//  AppTheme.swift
//  PDFViewer
//
//  Core Design System - Theme Manager
//

import SwiftUI

enum ThemePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return AppStrings.Settings.themeSystem
        case .light: return AppStrings.Settings.themeLight
        case .dark: return AppStrings.Settings.themeDark
        }
    }

    var subtitle: String {
        switch self {
        case .system: return AppStrings.Settings.themeSystemSubtitle
        case .light: return AppStrings.Settings.themeLightSubtitle
        case .dark: return AppStrings.Settings.themeDarkSubtitle
        }
    }

    var iconName: String {
        switch self {
        case .system: return AppImages.themeSystem
        case .light: return AppImages.themeLight
        case .dark: return AppImages.themeDark
        }
    }

    var previewColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Main theme manager that provides access to all design tokens.
/// Use as an `@EnvironmentObject` throughout the app.
final class AppTheme: ObservableObject {
    @Published var themePreference: ThemePreference {
        didSet {
            UserDefaultsHelper.shared.savedThemePreference = themePreference.rawValue
            syncColorScheme()
        }
    }

    @Published private(set) var colorScheme: ColorScheme = .light

    static let shared = AppTheme()

    init() {
        let saved = UserDefaultsHelper.shared.savedThemePreference
        themePreference = ThemePreference(rawValue: saved) ?? .system
        syncColorScheme()
    }

    var isDarkMode: Bool {
        colorScheme == .dark
    }

    var preferredColorScheme: ColorScheme? {
        switch themePreference {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    func setThemePreference(_ preference: ThemePreference) {
        themePreference = preference
    }

    private func syncColorScheme() {
        switch themePreference {
        case .system:
            colorScheme = UITraitCollection.current.userInterfaceStyle == .dark ? .dark : .light
        case .light:
            colorScheme = .light
        case .dark:
            colorScheme = .dark
        }
    }
}

// MARK: - Environment Key
private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme()
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

// MARK: - View Extension
extension View {
    /// Applies the app theme environment object
    func withAppTheme(_ theme: AppTheme = .shared) -> some View {
        self.environmentObject(theme)
    }
}
