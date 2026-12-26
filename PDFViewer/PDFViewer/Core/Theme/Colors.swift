//
//  Colors.swift
//  PDFViewer
//
//  Core Design System - Color Definitions
//

import SwiftUI

/// App-wide color definitions with automatic dark/light mode support.
/// Use these semantic colors instead of hardcoded Color values.
enum AppColors {

    // MARK: - Tokens

    // Use these in new code. The older names further down point here and go away
    // as each screen is rebuilt.

    /// Screen background
    static let ground = Color(lightHex: 0xF1F2F7, darkHex: 0x0E0F1C)

    /// Controls, sheets and grouped rows
    static let surface = Color(lightHex: 0xFFFFFF, darkHex: 0x1E2035)

    /// Quiet fill for tracks, neutral buttons and empty covers
    static let fill = Color(lightHex: 0xE4E6EE, darkHex: 0x2A2D45)

    /// Titles and icons
    static let ink = Color(lightHex: 0x15172B, darkHex: 0xF2F3FA)

    /// Metadata
    static let inkSecondary = Color(lightHex: 0x5C6078, darkHex: 0xA6AAC4, lightContrastHex: 0x3C4056, darkContrastHex: 0xD2D5E6)

    /// Main action and selection, as a fill behind white
    static let accent = Color(lightHex: 0x383D94, darkHex: 0x5A60C8)

    /// The accent for text and icons, lighter in dark mode so it stays readable
    static let accentText = Color(lightHex: 0x383D94, darkHex: 0xA9AEF5)

    /// Selected tool or row
    static let accentSoft = Color(lightHex: 0xE6E8F6, darkHex: 0x2B2F6B)

    /// Large feature cards such as Continue reading, always behind white text
    static let feature = Color(lightHex: 0x383D94, darkHex: 0x2B2F6B)

    /// iPad sidebar
    static let sidebar = Color(lightHex: 0xE6E9F2, darkHex: 0x15172A)

    /// Reading position, and nothing else
    static let ribbon = Color(lightHex: 0xF26B59, darkHex: 0xF26B59)

    /// The highlighted line on the app icon's page
    static let iconHighlight = Color(lightHex: 0xFFD43B, darkHex: 0xFFD43B)
    
    // MARK: - Backgrounds
    
    /// Main background color (white/dark gray)
    static var background: Color { ground }
    
    /// Tertiary background for grouped content
    static var surfaceSecondary: Color { surface }
    
    /// Elevated surface for toolbars and import headers
    static var surfaceLight: Color { fill }

    /// Unselected filter pill background
    static var pillUnselectedBackground: Color { surface }

    /// Unselected filter pill border
    static var pillUnselectedBorder: Color {
        Color(.separator).opacity(0.6)
    }
    
    // MARK: - Brand Colors
    
    /// Fill for the main action. For text and icons use `accentText`.
    static var brandPrimary: Color { accent }
    
    /// No longer coral: coral is `ribbon`, and only marks reading position.
    static var brandSecondary: Color { accent }
    
    /// Tinted brand surface for cards and highlights
    static var brandSurface: Color { accentSoft }
    
    /// Elevated card surface above standard cardBackground
    static var elevatedSurface: Color { surface }
    
    /// Pressed state for interactive elements
    static var interactivePressed: Color {
        Color(light: Color.black.opacity(0.06),
              dark: Color.white.opacity(0.08))
    }
    
    /// Muted destructive background
    static var destructiveMuted: Color {
        Color(light: Color(.systemRed).opacity(0.12),
              dark: Color(.systemRed).opacity(0.22))
    }
    
    /// Splash / launch screen background (matches LaunchBackground colorset)
    static var splashBackground: Color {
        Color(red: 0.22, green: 0.24, blue: 0.58)
    }
    
    /// Primary brand color (maps to brandPrimary)
    static var primary: Color { accent }
    
    /// Success color
    static var success: Color {
        Color(.systemGreen)
    }
    
    /// Warning color
    static var warning: Color {
        Color(.systemOrange)
    }
    
    /// Error/destructive color
    static var error: Color {
        Color(.systemRed)
    }
    
    // MARK: - Text Colors
    
    /// Primary label color
    static var textPrimary: Color { ink }
    
    /// Secondary label color
    static var textSecondary: Color { inkSecondary }
    
    /// Tertiary label color
    static var textTertiary: Color { inkSecondary }
    
    /// Text on primary color (for buttons, etc.)
    static var onPrimary: Color {
        Color.white
    }
    
    // MARK: - Semantic Colors
    
    /// Favorite heart color. Red is kept for deleting.
    static var favorite: Color { accentText }
    
    /// Inactive/disabled color
    static var inactive: Color {
        Color(.systemGray3)
    }
    
    /// Separator/divider color
    static var separator: Color {
        Color(.separator)
    }
    
    /// Placeholder color
    static var placeholder: Color {
        Color(.systemGray3)
    }

    /// Secondary button background (cancel, neutral actions)
    static var secondaryButtonBackground: Color { fill }

    /// Subtle tinted circle behind alert/premium icons
    static var iconBadgeBackground: Color { accentSoft }

    /// Modal scrim overlay
    static var scrim: Color {
        Color(light: Color.black.opacity(0.4),
              dark: Color.black.opacity(0.55))
    }
    
    /// Tap-catcher overlay (nearly invisible)
    static var tapCatcher: Color {
        Color.black.opacity(0.001)
    }
    
    /// Chat bubble — user message
    static var chatBubbleUser: Color { accent }
    
    /// Chat bubble — assistant message
    static var chatBubbleAssistant: Color { surface }
    
    /// Slider track fill
    static var sliderTrack: Color { accent }
    
    /// Slider track background
    static var sliderTrackBackground: Color { fill }
    
    // MARK: - Filter/Folder Colors
    
    static var filterAll: Color { accent }
    static var filterFavorite: Color { accent }
    static var filterRecent: Color { accent }
    
    static func folderColor(for index: Int) -> Color { accent }
    
    // MARK: - Shadow Colors
    
    static var shadowLight: Color {
        Color(light: Color.black.opacity(0.08),
              dark: Color.white.opacity(0.05))
    }
    
    static var shadowMedium: Color {
        Color(light: Color.black.opacity(0.15),
              dark: Color.white.opacity(0.08))
    }
    
    static var shadowHeavy: Color {
        Color(light: Color.black.opacity(0.3),
              dark: Color.white.opacity(0.12))
    }
    
    // MARK: - Toast/Overlay
    
    static var toastBackground: Color {
        Color.black.opacity(0.8)
    }
    
    /// Overlay background (adapts to theme)
    static var overlayBackground: Color { surface }
    
    /// Card background for list items
    static var cardBackground: Color { surface }
    
    /// Favorite button background
    static var buttonBackground: Color { fill }
    
    // MARK: - Gradient Colors
    
    static var primaryGradient: [Color] { [accent, accent] }

    static var thumbnailGradient: [Color] { [fill, fill] }
}

// MARK: - Color Extension for Theme Support
extension Color {
    init(lightHex: UInt32, darkHex: UInt32) {
        self.init(light: Color(hex: lightHex), dark: Color(hex: darkHex))
    }

    /// The last two are used when Increase Contrast is on.
    init(lightHex: UInt32, darkHex: UInt32, lightContrastHex: UInt32, darkContrastHex: UInt32) {
        self = Color(UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high { return UIColor(Color(hex: isDark ? darkContrastHex : lightContrastHex)) }
            return UIColor(Color(hex: isDark ? darkHex : lightHex))
        })
    }

    private init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// Creates a color that adapts to light/dark mode
    init(light: Color, dark: Color) {
        self = Color(UIColor { traitCollection in
            switch traitCollection.userInterfaceStyle {
            case .dark:
                return UIColor(dark)
            default:
                return UIColor(light)
            }
        })
    }
}
