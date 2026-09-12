//
//  AppCard.swift
//  PDFViewer
//
//  Reusable card container with solid surface styling.
//

import SwiftUI

struct AppCard<Content: View>: View {
    var cornerRadius: CGFloat = AppSpacing.cornerRadiusXL
    var elevated: Bool = false
    @ViewBuilder let content: () -> Content
    
    var body: some View {
        content()
            .modifier(CardStyleModifier(cornerRadius: cornerRadius, elevated: elevated))
    }
}

private struct CardStyleModifier: ViewModifier {
    let cornerRadius: CGFloat
    let elevated: Bool
    
    func body(content: Content) -> some View {
        if elevated {
            content.appElevatedCardStyle(cornerRadius: cornerRadius)
        } else {
            content.appCardStyle(cornerRadius: cornerRadius)
        }
    }
}

#Preview("Light") {
    AppCard {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Card Title")
                .cardTitleStyle()
            Text("Card subtitle text")
                .subheadlineStyle()
        }
        .padding(AppSpacing.md)
    }
    .padding()
    .background(AppColors.background)
}

#Preview("Dark") {
    AppCard {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            Text("Card Title")
                .cardTitleStyle()
            Text("Card subtitle text")
                .subheadlineStyle()
        }
        .padding(AppSpacing.md)
    }
    .padding()
    .background(AppColors.background)
    .preferredColorScheme(.dark)
}
