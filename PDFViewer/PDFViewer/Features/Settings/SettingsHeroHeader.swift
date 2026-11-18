//
//  SettingsHeroHeader.swift
//  PDFViewer
//
//  Branded hero banner for the settings screen.
//

import SwiftUI

struct SettingsHeroHeader: View {
    let isPremium: Bool
    let planName: String

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusXL, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                AppColors.brandPrimary.opacity(0.95),
                                AppColors.brandSecondary.opacity(0.85)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Circle()
                    .fill(AppColors.onPrimary.opacity(0.08))
                    .frame(width: 120, height: 120)
                    .offset(x: geometry.size.width * 0.55, y: -30)

                Circle()
                    .fill(AppColors.onPrimary.opacity(0.06))
                    .frame(width: 80, height: 80)
                    .offset(x: -20, y: 40)

                VStack(alignment: .leading, spacing: AppSpacing.md) {
                    HStack(alignment: .top) {
                        ZStack {
                            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusMD, style: .continuous)
                                .fill(AppColors.onPrimary.opacity(0.2))
                                .frame(width: 52, height: 52)

                            Image(systemName: AppImages.book)
                                .font(AppFonts.iconMedium)
                                .foregroundColor(AppColors.onPrimary)
                        }

                        Spacer()

                        planBadge
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                        Text(AppStrings.Settings.appName)
                            .font(AppFonts.title2.weight(.bold))
                            .foregroundColor(AppColors.onPrimary)

                        Text(AppStrings.Settings.heroSubtitle)
                            .font(AppFonts.subheadline)
                            .foregroundColor(AppColors.onPrimary.opacity(0.85))
                    }

                    if isPremium {
                        HStack(spacing: AppSpacing.xs) {
                            Image(systemName: AppImages.crown)
                                .font(AppFonts.caption)
                            Text(planName)
                                .font(AppFonts.caption.weight(.semibold))
                        }
                        .foregroundColor(AppColors.onPrimary.opacity(0.9))
                        .padding(.horizontal, AppSpacing.sm)
                        .padding(.vertical, AppSpacing.xxs)
                        .background(AppColors.onPrimary.opacity(0.15), in: Capsule())
                    }
                }
                .padding(AppSpacing.lg)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 140)
        .appShadowMedium()
    }

    private var planBadge: some View {
        Text(isPremium ? AppStrings.Settings.active : AppStrings.Settings.freePlan)
            .font(AppFonts.captionBold)
            .foregroundColor(isPremium ? AppColors.primary : AppColors.onPrimary)
            .padding(.horizontal, AppSpacing.sm)
            .padding(.vertical, AppSpacing.xxs)
            .background(
                Capsule()
                    .fill(isPremium ? AppColors.onPrimary : AppColors.onPrimary.opacity(0.2))
            )
    }
}

#Preview {
    VStack(spacing: AppSpacing.lg) {
        SettingsHeroHeader(isPremium: false, planName: AppStrings.Settings.freePlan)
        SettingsHeroHeader(isPremium: true, planName: "Yearly Subscription")
    }
    .padding()
    .background(AppColors.background)
}
