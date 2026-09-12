//
//  AppFilterPill.swift
//  PDFViewer
//
//  Animated filter pill with matched geometry selection indicator.
//

import SwiftUI

struct AppFilterPill: View {
    let title: String
    let count: Int
    let color: Color
    let isSelected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    
    var body: some View {
        Button {
            AppHaptics.selection()
            withAnimation(AppAnimations.smoothSpring) {
                action()
            }
        } label: {
            VStack(spacing: AppSpacing.xxs) {
                HStack(spacing: AppSpacing.xxs) {
                    Text(title)
                        .font(AppFonts.iconSmall)
                        .foregroundColor(isSelected ? AppColors.onPrimary : AppColors.textPrimary)
                    
                    Text("\(count)")
                        .font(AppFonts.badge)
                        .foregroundColor(isSelected ? AppColors.onPrimary.opacity(0.85) : AppColors.textSecondary)
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, AppSpacing.sm)
                .padding(.vertical, AppSpacing.xs)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(color)
                            .matchedGeometryEffect(id: "filterPill", in: namespace)
                    } else {
                        Capsule()
                            .fill(AppColors.pillUnselectedBackground)
                            .overlay(
                                Capsule()
                                    .stroke(AppColors.pillUnselectedBorder, lineWidth: AppSpacing.borderNormal)
                            )
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    struct PreviewWrapper: View {
        @Namespace private var ns
        var body: some View {
            HStack {
                AppFilterPill(title: "All", count: 12, color: AppColors.filterAll, isSelected: true, namespace: ns) {}
                AppFilterPill(title: "Recent", count: 3, color: AppColors.filterRecent, isSelected: false, namespace: ns) {}
            }
            .padding()
        }
    }
    return PreviewWrapper()
}
