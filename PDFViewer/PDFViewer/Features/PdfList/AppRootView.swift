//
//  AppRootView.swift
//  PDFViewer
//
//  Picks the iPhone or iPad library, and shows the open document above either one.
//  The reader belongs to neither layout, so resizing the window keeps your place.
//

import SwiftUI

struct AppRootView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var controller = LibraryController.make()

    var body: some View {
        ZStack {
            Group {
                if DeviceLayout.isPad(horizontalSizeClass, verticalSizeClass) {
                    PadLibraryView(controller: controller, library: controller.library, plan: controller.plan)
                } else {
                    PhoneLibraryView(controller: controller, library: controller.library)
                }
            }
            .libraryPresentations(controller)
            // Also keeps the library's keyboard shortcuts out of the reader.
            .disabled(controller.openDocument != nil)
            .accessibilityHidden(controller.openDocument != nil)

            if let pdf = controller.openDocument {
                PDFViewerView(pdfFile: pdf, onClose: controller.closeDocument)
                    .id(pdf.key)
                    .transition(reduceMotion ? .opacity : .openFromCover(controller.openedFrom))
                    .zIndex(1)
            }
        }
        .animation(AppAnimations.smoothSpring, value: controller.openDocument)
        .onAppear { controller.library.onViewAppear() }
    }
}

private extension AnyTransition {
    /// The page grows out of the cover that was tapped. Closing is a quick fade.
    static func openFromCover(_ frame: CGRect?) -> AnyTransition {
        guard let frame else { return .opacity }
        return .asymmetric(
            insertion: .modifier(active: OpenFromCover(frame: frame, progress: 0),
                                 identity: OpenFromCover(frame: frame, progress: 1)),
            removal: .scale(scale: 0.96).combined(with: .opacity)
        )
    }
}

private struct OpenFromCover: ViewModifier, Animatable {
    let frame: CGRect
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .opacity(min(1, progress * 3))
            .visualEffect { [frame, progress] content, proxy in
                let screen = proxy.frame(in: .global)
                let start = frame.width / max(1, screen.width)
                let remaining = 1 - progress
                return content
                    .scaleEffect(start + (1 - start) * progress)
                    .offset(x: (frame.midX - screen.midX) * remaining, y: (frame.midY - screen.midY) * remaining)
            }
    }
}

#Preview {
    AppRootView()
        .environmentObject(AppTheme.shared)
        .environmentObject(DrawingToolManager.dummyData())
}
