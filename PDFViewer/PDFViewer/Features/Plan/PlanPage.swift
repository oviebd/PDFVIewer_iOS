import SwiftUI
import RevenueCat
import RevenueCatUI

struct PlanPage: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                PaywallView(displayCloseButton: false)
                    .onPurchaseCompleted { _ in
                        dismiss()
                    }
                    .onRestoreCompleted { _ in
                        dismiss()
                    }
            }
            
            SolidIconButton(
                systemName: AppImages.close,
                size: AppSpacing.iconButtonSize,
                iconSize: AppFonts.title2,
                backgroundColor: AppColors.elevatedSurface,
                foregroundColor: AppColors.textSecondary,
                action: { dismiss() }
            )
            .padding(.top, AppSpacing.lg + 25)
            .padding(.trailing, AppSpacing.md)
        }
        .appScreenBackground()
        .ignoresSafeArea(.all, edges: .top)
    }
}

#Preview {
    PlanPage()
}
