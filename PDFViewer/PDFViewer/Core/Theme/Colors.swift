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
    
    // MARK: - Backgrounds
    
    /// Main background color (white/dark gray)
    static var background: Color {
        Color(.systemBackground)
    }
    
    /// Secondary background for cards, surfaces
    static var surface: Color {
        Color(.secondarySystemBackground)
    }
    
    /// Tertiary background for grouped content
    static var surfaceSecondary: Color {
        Color(.tertiarySystemBackground)
    }
    
    /// Elevated surface for toolbars and import headers
    static var surfaceLight: Color {
        Color(light: Color(red: 0.96, green: 0.97, blue: 0.98),
              dark: Color(red: 0.20, green: 0.20, blue: 0.22))
    }

    /// Unselected filter pill background
    static var pillUnselectedBackground: Color {
        Color(.tertiarySystemBackground)
    }

    /// Unselected filter pill border
    static var pillUnselectedBorder: Color {
        Color(.separator).opacity(0.6)
    }
    
    // MARK: - Brand Colors
    
    /// Primary brand color
    static var primary: Color {
        Color(.systemBlue)
    }
    
    /// Secondary/accent color
    static var accent: Color {
        Color(.systemBlue)
    }
    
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
    static var textPrimary: Color {
        Color(.label)
    }
    
    /// Secondary label color
    static var textSecondary: Color {
        Color(.secondaryLabel)
    }
    
    /// Tertiary label color
    static var textTertiary: Color {
        Color(.tertiaryLabel)
    }
    
    /// Text on primary color (for buttons, etc.)
    static var onPrimary: Color {
        Color.white
    }
    
    // MARK: - Semantic Colors
    
    /// Favorite heart color
    static var favorite: Color {
        Color(.systemRed)
    }
    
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
    static var secondaryButtonBackground: Color {
        Color(.quaternarySystemFill)
    }

    /// Subtle tinted circle behind alert/premium icons
    static var iconBadgeBackground: Color {
        Color(light: Color(.systemBlue).opacity(0.12),
              dark: Color(.systemBlue).opacity(0.22))
    }

    /// Modal scrim overlay
    static var scrim: Color {
        Color.black.opacity(0.4)
    }
    
    // MARK: - Filter/Folder Colors
    
    static var filterAll: Color { Color(.systemBlue) }
    static var filterFavorite: Color { Color(.systemRed) }
    static var filterRecent: Color { Color(.systemGreen) }
    
    /// Colors for custom folders (cycles through)
    static let folderColors: [Color] = [
        .purple, .orange, .teal, .pink, .indigo, .cyan
    ]
    
    static func folderColor(for index: Int) -> Color {
        folderColors[index % folderColors.count]
    }
    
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
    static var overlayBackground: Color {
        Color(.systemBackground)
    }
    
    /// Card background for list items
    static var cardBackground: Color {
        Color(.secondarySystemBackground)
    }
    
    /// Favorite button background
    static var buttonBackground: Color {
        Color(.tertiarySystemBackground)
    }
    
    // MARK: - Gradient Colors
    
    static var primaryGradient: [Color] {
        [primary, primary.opacity(0.85)]
    }

    static var premiumGradient: [Color] {
        [primary, primary.opacity(0.85)]
    }
    
    static var thumbnailGradient: [Color] {
        [Color(.systemGray6), Color(.systemGray5)]
    }

    // MARK: - Toolbar / Annotation Tools

    static var toolSelected: Color {
        Color(light: Color(red: 1.0, green: 0.34, blue: 0.13),
              dark: Color(red: 1.0, green: 0.45, blue: 0.25))
    }

    static var toolUnselected: Color {
        Color(.secondaryLabel)
    }
    
    // MARK: - Annotation Colors
    
    static let annotationColors: [UIColor] = [
        .red, .green, .blue, .yellow, .orange, .purple, .black, .gray
    ]
    
    // MARK: - Disabled state
    
    static var disabledToolColor: Color {
        Color(light: Color(red: 0.2, green: 0.25, blue: 0.35).opacity(0.3),
              dark: Color(.secondaryLabel).opacity(0.35))
    }
}

// MARK: - Color Extension for Theme Support
extension Color {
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
