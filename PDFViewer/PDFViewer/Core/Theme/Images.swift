//
//  Images.swift
//  PDFViewer
//
//  Core Design System - Image/Icon Names
//

import SwiftUI

/// Centralized SF Symbol names used throughout the app.
/// Use these instead of hardcoded string literals.
enum AppImages {
    
    // MARK: - Navigation & Actions
    
    /// Back chevron
    static let back = "chevron.left"
    
    /// Close/dismiss
    static let close = "xmark"
    
    /// More options (ellipsis)
    static let more = "ellipsis.circle"
    
    /// Download/import
    static let download = "square.and.arrow.down"

    /// Settings gear
    static let settings = "gearshape"

    /// Theme: follow system
    static let themeSystem = "circle.lefthalf.filled"

    /// Theme: light
    static let themeLight = "sun.max.fill"

    /// Theme: dark
    static let themeDark = "moon.fill"

    /// Premium membership
    static let crown = "crown.fill"

    /// Restore purchases
    static let restore = "arrow.clockwise"

    /// Manage billing / subscription
    static let creditCard = "creditcard"

    /// Forward chevron
    static let chevronRight = "chevron.right"

    // MARK: - iCloud Sync

    /// iCloud backup entry / generic cloud
    static let cloud = "icloud"

    /// Upload to iCloud
    static let cloudUpload = "icloud.and.arrow.up"

    /// Download / import from iCloud
    static let cloudDownload = "icloud.and.arrow.down"

    /// Row badge: document is backed up to iCloud
    static let cloudDone = "checkmark.icloud.fill"

    /// iCloud unavailable / signed out
    static let cloudSlash = "icloud.slash"
    
    // MARK: - Documents
    
    /// Document icon
    static let document = "doc.fill"
    
    /// Book icon
    static let book = "book.fill"
    
    // MARK: - Favorites
    
    /// Heart outline (not favorite)
    static let heart = "heart"
    
    /// Heart filled (favorite)
    static let heartFill = "heart.fill"
    
    // MARK: - Folders & Organization
    
    /// Folder with plus badge
    static let folderAdd = "folder.badge.plus"
    
    /// Plus in circle (add action)
    static let addCircle = "plus.circle.fill"
    
    /// Trash/delete
    static let trash = "trash"
    
    // MARK: - Selection
    
    /// Checkmark in circle (selected)
    static let checkCircle = "checkmark.circle.fill"
    
    /// Empty circle (unselected)
    static let circle = "circle"
    
    // MARK: - Editing & Annotations
    
    /// Undo action
    static let undo = "arrow.uturn.backward"
    
    /// Redo action
    static let redo = "arrow.uturn.forward"
    
    /// Line/stroke settings
    static let lineSettings = "line.3.horizontal"
    
    // MARK: - Zoom & View
    
    /// Zoom in
    static let zoomIn = "plus.magnifyingglass"
    
    /// Zoom out
    static let zoomOut = "minus.magnifyingglass"
    
    /// Brightness/sun
    static let brightness = "sun.max.fill"
    
    /// AI assistant
    static let ai = "sparkles"
    
    /// Search
    static let search = "magnifyingglass"
    
    /// List layout
    static let listBullet = "list.bullet"
    
    /// Grid layout
    static let squareGrid2x2 = "square.grid.2x2"
    
    // MARK: - Labels & Menu
    
    /// Delete label
    static let deleteLabel = "Delete"
    
    /// Move label (for swipe action)
    static let moveLabel = "Move"
}

// MARK: - Icon View Helpers
extension Image {
    /// Creates an SF Symbol image with standard styling
    static func icon(_ name: String) -> Image {
        Image(systemName: name)
    }
}

// MARK: - Convenience View Modifier
extension View {
    /// Apply standard icon styling
    func iconStyle(size: Font = AppFonts.iconMedium, color: Color = AppColors.textPrimary) -> some View {
        self
            .font(size)
            .foregroundColor(color)
    }
}
