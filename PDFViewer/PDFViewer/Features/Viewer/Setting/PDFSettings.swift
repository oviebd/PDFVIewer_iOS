//
//  PDFSettings.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 25/3/25.
//

import SwiftUI

/// How pages look and move. Remembered for every document.
class PDFSettings: ObservableObject {
    @Published var readingMode: ReadingMode
    /// One page at a time, instead of scrolling through them.
    @Published var turnsPages: Bool

    init(readingMode: ReadingMode = .normal, turnsPages: Bool = false) {
        self.readingMode = readingMode
        self.turnsPages = turnsPages
    }
}
