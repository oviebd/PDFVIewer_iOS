//
//  CloudModel.swift
//  PDFViewer
//

import Foundation

/// Apple's cloud model. Hidden until Apple has approved the app.
///
/// To switch it on after approval: add Apple's Private Cloud Compute entitlement to the
/// app, set `isApproved` to true, and check Ask and a summary on a real iPhone.
enum CloudModel {
    static let isApproved = false
    static let key = "askUsesCloudModel"

    /// People choose this themselves in Settings.
    static var isOn: Bool { isApproved && UserDefaults.standard.bool(forKey: key) }
}
