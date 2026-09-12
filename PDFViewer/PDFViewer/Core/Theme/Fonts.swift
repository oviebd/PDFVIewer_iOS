//
//  Fonts.swift
//  PDFViewer
//
//  Core Design System - Typography
//

import SwiftUI

/// App-wide typography definitions.
/// Use these instead of inline `.font()` modifiers.
enum AppFonts {
    
    // MARK: - Standard Text Styles
    
    /// Large title for main headers
    static var largeTitle: Font {
        .largeTitle
    }
    
    /// Title for section headers
    static var title: Font {
        .title
    }
    
    /// Secondary title
    static var title2: Font {
        .title2
    }
    
    /// Headline for card titles, list items
    static var headline: Font {
        .headline
    }
    
    /// Body text for content
    static var body: Font {
        .body
    }
    
    /// Bold body text
    static var bodyBold: Font {
        .body.bold()
    }
    
    /// Bold caption text
    static var captionBold: Font {
        .caption.bold()
    }
    
    /// Subheadline for secondary info
    static var subheadline: Font {
        .subheadline
    }
    
    /// Caption for timestamps, metadata
    static var caption: Font {
        .caption
    }
    
    /// Footnote for legal text, very small info
    static var footnote: Font {
        .footnote
    }
    
    // MARK: - Custom Icon Fonts
    
    /// Small icons (filter pills, etc.)
    static var iconSmall: Font {
        .system(size: 14, weight: .semibold)
    }
    
    /// Medium icons (toolbar buttons)
    static var iconMedium: Font {
        .system(size: 18, weight: .semibold)
    }
    
    /// Large icons (FAB, main actions)
    static var iconLarge: Font {
        .system(size: 24, weight: .bold)
    }
    
    /// Extra large icons (empty state)
    static var iconXLarge: Font {
        .system(size: 64)
    }
    
    // MARK: - Custom Sized Fonts
    
    /// Selection indicator icon
    static var selectionIcon: Font {
        .system(size: 24)
    }
    
    /// Control button icon
    static var controlButton: Font {
        .title
    }
    
    /// Page progress text
    static var pageProgress: Font {
        .system(size: 14, weight: .medium)
    }
    
    /// Undo/Redo buttons
    static var undoRedo: Font {
        .system(size: 20, weight: .bold)
    }
    
    /// Favorite button icon
    static var favoriteIcon: Font {
        .system(size: 20, weight: .medium)
    }
    
    // MARK: - Display Tokens
    
    /// Section header in settings and grouped screens
    static var sectionTitle: Font {
        .footnote.weight(.semibold)
    }
    
    /// Card / list item title
    static var cardTitle: Font {
        .headline
    }
    
    /// Metadata line (author, page count, timestamps)
    static var metadata: Font {
        .subheadline
    }
    
    /// Small badge / count label
    static var badge: Font {
        .caption2.weight(.semibold)
    }
    
    /// Modal title
    static var modalTitle: Font {
        .title3.weight(.bold)
    }
    
    /// Primary button label
    static var buttonLabel: Font {
        .headline
    }
    
    /// Splash screen app name
    static var splashTitle: Font {
        .largeTitle.weight(.bold)
    }
    
    /// Splash screen logo icon
    static var splashIcon: Font {
        .system(size: AppSpacing.xxxl, weight: .semibold)
    }
    
    /// Large success / empty state icon
    static var stateIconLarge: Font {
        .system(size: 64)
    }
    
    /// Medium state icon (modals)
    static var stateIconMedium: Font {
        .system(size: 48, weight: .bold)
    }
}

// MARK: - Text Style Modifiers
extension View {
    /// Apply headline style with primary color
    func headlineStyle() -> some View {
        self
            .font(AppFonts.headline)
            .foregroundColor(AppColors.textPrimary)
    }
    
    /// Apply subheadline style with secondary color
    func subheadlineStyle() -> some View {
        self
            .font(AppFonts.subheadline)
            .foregroundColor(AppColors.textSecondary)
    }
    
    /// Apply caption style with tertiary color
    func captionStyle() -> some View {
        self
            .font(AppFonts.caption)
            .foregroundColor(AppColors.textTertiary)
    }
    
    /// Apply title style for empty states
    func emptyStateTitleStyle() -> some View {
        self
            .font(AppFonts.title2)
            .fontWeight(.semibold)
            .foregroundColor(AppColors.textPrimary)
    }
    
    /// Apply section header style (settings, grouped lists)
    func sectionHeaderStyle() -> some View {
        self
            .font(AppFonts.sectionTitle)
            .foregroundColor(AppColors.textSecondary)
            .textCase(.uppercase)
    }
    
    /// Apply primary button label style
    func primaryButtonLabelStyle() -> some View {
        self
            .font(AppFonts.buttonLabel)
            .foregroundColor(AppColors.onPrimary)
    }
    
    /// Apply card title style
    func cardTitleStyle() -> some View {
        self
            .font(AppFonts.cardTitle)
            .foregroundColor(AppColors.textPrimary)
    }
}
