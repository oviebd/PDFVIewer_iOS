//
//  CloudNotifications.swift
//  PDFViewer
//
//  Step 4 — Cross-screen refresh signal.
//  Posted after a cloud import (or upload) mutates the local library so any
//  live PDF list can reload. Additive: existing screens simply ignore it.
//

import Foundation

extension Notification.Name {
    /// Posted when the local PDF library changes as a result of a cloud
    /// operation (import inserts a new row; upload flips a sync badge).
    static let pdfLibraryDidChange = Notification.Name("com.pdfviewer.pdfLibraryDidChange")
}
