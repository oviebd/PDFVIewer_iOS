//
//  PaywallPage.swift
//  PDFViewer
//
//  The paywall designed in the RevenueCat dashboard, for the current offering.
//

import RevenueCat
import RevenueCatUI
import SwiftUI

struct PaywallPage: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // Closes itself after a purchase. The dashboard design has its own close button;
        // this one only shows on RevenueCat's fallback paywall.
        PaywallView(displayCloseButton: true)
            .onRestoreCompleted { info in
                // Also called when there was nothing to restore, so the page stays open then.
                if info.entitlements[RevenueCatConfig.entitlementId]?.isActive == true { dismiss() }
            }
    }
}
