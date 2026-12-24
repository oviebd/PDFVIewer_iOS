//
//  RibbonProgress.swift
//  PDFViewer
//
//  The coral bookmark ribbon: how far into a document you are.
//

import SwiftUI

/// A strip with a V cut into its lower end.
struct RibbonShape: Shape {
    var notch: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - min(notch, rect.height)))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// Hangs from the top of a cover. Full length means finished.
struct RibbonProgress: View {
    /// 0...1
    let progress: Double
    let coverHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A document you have only just opened still shows a ribbon you can see.
    private static let shortest = 0.16

    static func length(progress: Double, coverHeight: CGFloat) -> CGFloat {
        coverHeight * min(1, max(shortest, progress))
    }

    private var width: CGFloat {
        min(13, max(7, coverHeight * 0.075))
    }

    var body: some View {
        RibbonShape(notch: width * 0.54)
            .fill(AppColors.ribbon)
            .frame(width: width, height: Self.length(progress: progress, coverHeight: coverHeight))
            .animation(reduceMotion ? nil : AppAnimations.smoothSpring, value: progress)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(alignment: .top, spacing: AppSpacing.lg) {
        ForEach([0.02, 0.38, 0.64, 1], id: \.self) { progress in
            RibbonProgress(progress: progress, coverHeight: 160)
        }
    }
    .padding()
}
