//
//  LibraryLayoutMode.swift
//  PDFViewer
//
//  Library list/grid display preference.
//

import Foundation

enum LibraryLayoutMode: String, CaseIterable {
    case list
    case grid
    
    var toggleIcon: String {
        switch self {
        case .list: return AppImages.squareGrid2x2
        case .grid: return AppImages.listBullet
        }
    }
    
    var accessibilityLabel: String {
        switch self {
        case .list: return AppStrings.PDFList.layoutGrid
        case .grid: return AppStrings.PDFList.layoutList
        }
    }
    
    mutating func toggle() {
        self = self == .list ? .grid : .list
    }
}
