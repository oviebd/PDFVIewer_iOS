//
//  AppSettingsSection.swift
//  PDFViewer
//
//  Grouped rows with a small heading, used in Settings and iCloud backup.
//

import SwiftUI

struct AppSettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text(title)
                .font(AppFonts.sectionTitle)
                .foregroundColor(AppColors.inkSecondary)
                .padding(.horizontal, AppSpacing.md)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0, content: content)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appGroupBackground()
        }
    }
}

extension View {
    /// The white rounded card behind grouped rows.
    func appGroupBackground() -> some View {
        background(AppColors.surface, in: RoundedRectangle(cornerRadius: AppSpacing.radiusGroup, style: .continuous))
    }
}

/// A line between two rows of a group.
struct AppRowDivider: View {
    var body: some View {
        Divider().padding(.horizontal, AppSpacing.md)
    }
}

/// Title on the left, value and icon on the right. Stacks when the text is very large.
struct AppRowLabel: View {
    let title: String
    var value: String?
    var icon: String? = AppImages.chevronRight
    var isLoading = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xxs))
                : AnyLayout(HStackLayout(spacing: AppSpacing.sm))
            layout {
                Text(title).foregroundColor(AppColors.ink)
                if !typeSize.isAccessibilitySize { Spacer(minLength: AppSpacing.xs) }
                if let value { Text(value).foregroundColor(AppColors.inkSecondary) }
            }
            if typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            if isLoading {
                ProgressView()
            } else if let icon {
                Image(systemName: icon)
                    .font(AppFonts.caption.weight(.semibold))
                    .foregroundColor(AppColors.inkSecondary)
                    .accessibilityHidden(true)
            }
        }
        .font(AppFonts.body)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, AppSpacing.md)
        .padding(.vertical, AppSpacing.xs)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }
}

/// A row that opens something or does something.
struct AppActionRow: View {
    let title: String
    var value: String?
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) { AppRowLabel(title: title, value: value, isLoading: isLoading) }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .disabled(isLoading)
    }
}

/// A row that lets you pick one of a few options from a menu.
struct AppChoiceRow<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    private var current: String { options.first { $0.value == selection }?.title ?? "" }

    var body: some View {
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.value) { Text($0.title).tag($0.value) }
            }
        } label: {
            AppRowLabel(title: title, value: current, icon: "chevron.up.chevron.down")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(current)
    }
}
