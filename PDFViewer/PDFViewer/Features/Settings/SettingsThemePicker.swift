import SwiftUI

struct SettingsThemePicker: View {
    @Binding var selection: ThemePreference

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text(AppStrings.Settings.theme)
                .font(AppFonts.subheadline.weight(.semibold))
                .foregroundColor(AppColors.textPrimary)
            
            HStack(spacing: AppSpacing.sm) {
                ForEach(ThemePreference.allCases) { preference in
                    ThemeOptionCard(
                        preference: preference,
                        isSelected: selection == preference
                    ) {
                        withAnimation(AppAnimations.smoothSpring) {
                            AppHaptics.selection()
                            selection = preference
                        }
                    }
                }
            }
        }
    }
}

private struct ThemeOptionCard: View {
    let preference: ThemePreference
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppSpacing.sm) {
                ZStack(alignment: .topTrailing) {
                    ThemePreviewChip(preference: preference)
                    
                    if isSelected {
                        Image(systemName: AppImages.checkCircle)
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.primary)
                            .padding(AppSpacing.xxs)
                            .background(AppColors.surface, in: Circle())
                            .offset(x: AppSpacing.xxs, y: -AppSpacing.xxs)
                    }
                }
                
                VStack(spacing: AppSpacing.xxs) {
                    Image(systemName: preference.iconName)
                        .font(AppFonts.caption)
                    Text(preference.displayName)
                        .font(AppFonts.captionBold)
                        .lineLimit(1)
                }
                .foregroundColor(isSelected ? AppColors.primary : AppColors.textPrimary)
            }
            .padding(AppSpacing.sm)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                    .fill(isSelected ? AppColors.brandSurface : AppColors.surfaceSecondary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusLG, style: .continuous)
                    .stroke(
                        isSelected ? AppColors.primary : Color.clear,
                        lineWidth: isSelected ? AppSpacing.borderThick : 0
                    )
            )
            .scaleEffect(isSelected ? 1.02 : 1.0)
        }
        .buttonStyle(AppPressableStyle())
        .animation(AppAnimations.smoothSpring, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(preference.displayName)
    }
}

private struct ThemePreviewChip: View {
    let preference: ThemePreference

    var body: some View {
        Group {
            if preference == .system {
                HStack(spacing: 0) {
                    previewContent
                        .frame(maxWidth: .infinity)
                        .environment(\.colorScheme, .light)
                    previewContent
                        .frame(maxWidth: .infinity)
                        .environment(\.colorScheme, .dark)
                }
            } else {
                previewContent
                    .environment(\.colorScheme, preference.previewColorScheme ?? .light)
            }
        }
        .frame(height: AppSpacing.xxxl + AppSpacing.xs)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSM, style: .continuous)
                .stroke(AppColors.separator.opacity(0.5), lineWidth: AppSpacing.borderThin)
        )
    }

    private var previewContent: some View {
        ZStack(alignment: .topLeading) {
            AppColors.background
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Capsule()
                    .fill(AppColors.surface)
                    .frame(height: AppSpacing.xs)
                Capsule()
                    .fill(AppColors.primary)
                    .frame(width: AppSpacing.xxl, height: AppSpacing.xxs)
                Capsule()
                    .fill(AppColors.surfaceSecondary)
                    .frame(width: AppSpacing.lg, height: AppSpacing.xxs)
            }
            .padding(AppSpacing.xs)
        }
    }
}

#Preview {
    SettingsThemePicker(selection: .constant(.system))
        .padding()
        .background(AppColors.background)
}
