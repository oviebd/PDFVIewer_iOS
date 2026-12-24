//
//  DeviceLayout.swift
//  PDFViewer
//
//  Decides between the iPhone and the iPad layout.
//

import SwiftUI

enum DeviceLayout {
    /// Room for a sidebar. Large iPhones are wide in landscape, but too short for the iPad layout.
    static func isPad(_ horizontal: UserInterfaceSizeClass?, _ vertical: UserInterfaceSizeClass?) -> Bool {
        horizontal == .regular && vertical == .regular
    }
}
