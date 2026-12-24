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

    static let storageKey = "libraryLayoutMode"
}
