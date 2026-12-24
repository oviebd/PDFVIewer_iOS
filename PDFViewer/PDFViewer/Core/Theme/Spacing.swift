//
//  Spacing.swift
//  PDFViewer
//
//  Core Design System - Spacing & Sizing
//

import SwiftUI

/// App-wide spacing, sizing, and dimension constants.
/// Use these instead of hardcoded numeric values.
enum AppSpacing {
    /// From the screen edge to the content, in line with the title above it.
    static func pageMargin(isPad: Bool) -> CGFloat { isPad ? 32 : 16 }

    
    // MARK: - Spacing Scale
    
    /// 4pt - Extra extra small spacing
    static let xxs: CGFloat = 4
    
    /// 8pt - Extra small spacing
    static let xs: CGFloat = 8
    
    /// 12pt - Small spacing
    static let sm: CGFloat = 12
    
    /// 16pt - Medium spacing (default)
    static let md: CGFloat = 16
    
    /// 20pt - Large spacing
    static let lg: CGFloat = 20
    
    /// 24pt - Extra large spacing
    static let xl: CGFloat = 24
    
    /// 30pt - Extra extra large spacing
    static let xxl: CGFloat = 30
    
    /// 40pt - Huge spacing
    static let xxxl: CGFloat = 40
    
    // MARK: - Shape Tokens

    /// Document covers
    static let radiusCover: CGFloat = 6

    /// Grouped rows
    static let radiusGroup: CGFloat = 22

    /// Feature cards
    static let radiusFeature: CGFloat = 26

    /// Covers are 4 wide by 5 tall, whatever the page size
    static let coverAspectRatio: CGFloat = 4 / 5

    // MARK: - Corner Radii
    
    /// 4pt - Extra small corner radius
    static let cornerRadiusXS: CGFloat = 4
    
    /// 6pt - Small corner radius
    static let cornerRadiusSM: CGFloat = 6
    
    /// 10pt - Medium corner radius
    static let cornerRadiusMD: CGFloat = 10
    
    /// 16pt - Large corner radius
    static let cornerRadiusLG: CGFloat = 16

    /// Extra large corner radius (cards, settings surfaces)
    static let cornerRadiusXL: CGFloat = radiusGroup

    /// Primary action button height
    static let buttonHeight: CGFloat = 48
    
    /// Modal / dialog action button height
    static let modalButtonHeight: CGFloat = 50
    
    /// Pill / capsule corner radius
    static let cornerRadiusPill: CGFloat = 100
    
    /// Standard icon button touch target (Apple HIG)
    static let iconButtonSize: CGFloat = 44
    
    /// Vertical spacing between settings sections
    static let sectionSpacing: CGFloat = 24
    
    /// List card inset horizontal padding
    static let listCardInset: CGFloat = 16
    
    /// List card vertical spacing between rows
    static let listCardSpacing: CGFloat = 10
    
    // MARK: - Component Sizes
    
    /// PDF thumbnail width
    static let thumbnailWidth: CGFloat = 56
    
    /// PDF thumbnail height
    static let thumbnailHeight: CGFloat = thumbnailWidth / coverAspectRatio
    
    /// Splash screen logo mark
    
    /// Floating action button size
    static let fabSize: CGFloat = 60
    
    /// Toolbar height
    static let toolbarHeight: CGFloat = 56

    /// Floating search fields and round buttons
    static let barHeight: CGFloat = 50
    
    /// Color indicator size (small)
    static let colorIndicatorSmall: CGFloat = 25
    
    /// Color indicator size (medium)
    static let colorIndicatorMedium: CGFloat = 36
    
    /// Color indicator container
    static let colorIndicatorContainer: CGFloat = 48
    
    /// Favorite button size
    static let favoriteButtonSize: CGFloat = 20
    
    /// Selection indicator size
    static let selectionIndicatorSize: CGFloat = 24
    
    // MARK: - Shadow Values
    
    /// Light shadow radius
    static let shadowRadiusLight: CGFloat = 4
    
    /// Medium shadow radius
    static let shadowRadiusMedium: CGFloat = 8
    
    /// Heavy shadow radius
    static let shadowRadiusHeavy: CGFloat = 20
    
    // MARK: - Line Widths
    
    /// Thin border/stroke
    static let borderThin: CGFloat = 0.5
    
    /// Normal border/stroke
    static let borderNormal: CGFloat = 1
    
    /// Thick border/stroke
    static let borderThick: CGFloat = 1.5
    
    /// Circle stroke width
    static let circleStroke: CGFloat = 2

    // MARK: - Adaptive Layout (iPad)

    /// Max readable width for settings and forms on iPad
    static let contentMaxWidth: CGFloat = 680

    /// Max width for modal cards and alerts on iPad
    static let modalMaxWidth: CGFloat = 420

    /// Minimum grid item width for library and AI grids
    static let gridItemMinWidth: CGFloat = 160

    /// Minimum sidebar width in split view
    static let splitViewMinSidebarWidth: CGFloat = 320

    /// Bottom clearance when multi-select bar is visible
    static let multiSelectBarClearance: CGFloat = 100
}

// MARK: - Padding Convenience Extensions
extension View {
    /// Apply standard horizontal padding
    func horizontalPadding(_ size: CGFloat = AppSpacing.md) -> some View {
        self.padding(.horizontal, size)
    }
    
    /// Apply standard vertical padding
    func verticalPadding(_ size: CGFloat = AppSpacing.md) -> some View {
        self.padding(.vertical, size)
    }
    
    /// Apply card-style padding
    func cardPadding() -> some View {
        self.padding(AppSpacing.md)
    }
    
    /// Apply list row padding
    func listRowPadding() -> some View {
        self.padding(.vertical, AppSpacing.xs)
    }
}
