//
//  SolidChrome.swift
//  PDFViewer
//
//  Opaque UI chrome helpers — avoids iOS 26 Liquid Glass and legacy blur/material layers.
//

import SwiftUI
import UIKit

enum SolidChrome {
    static func configureAppearance() {
        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = UIColor.systemBackground
        navigationAppearance.shadowColor = UIColor.separator

        let navigationBar = UINavigationBar.appearance()
        navigationBar.isTranslucent = false
        navigationBar.standardAppearance = navigationAppearance
        navigationBar.scrollEdgeAppearance = navigationAppearance
        navigationBar.compactAppearance = navigationAppearance

        let searchAppearance = UISearchBar.appearance()
        searchAppearance.searchBarStyle = .minimal
        searchAppearance.backgroundImage = UIImage()
        searchAppearance.scopeBarBackgroundImage = UIImage()
    }
}

extension View {
    /// Applies opaque navigation/search chrome without system glass layers.
    func solidNavigationChrome() -> some View {
        toolbarBackground(AppColors.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }

    /// Hides the system navigation bar so a custom overlay can use a normal-height top bar.
    func hiddenNavigationChrome() -> some View {
        navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar(.hidden, for: .navigationBar)
            .background {
                NavigationBarVisibilityController(isHidden: true)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
            }
    }

    /// Prevents SwiftUI from adding default glass button chrome on iOS 26+.
    func solidButtonChrome() -> some View {
        buttonStyle(.plain)
    }
    
    /// Standard screen background for scrollable content screens.
    func appScreenBackground() -> some View {
        background(AppColors.background.ignoresSafeArea())
    }
}

/// Reads the window's top safe-area inset (status bar / Dynamic Island) so custom chrome
/// can ignore extra NavigationStack padding that differs between simulator and device.
struct WindowTopSafeAreaReader: UIViewRepresentable {
    var onChange: (CGFloat) -> Void

    static var currentTopInset: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.first?.keyWindow ?? scenes.first?.windows.first
        return window?.safeAreaInsets.top ?? 0
    }

    func makeUIView(context: Context) -> UIView {
        let view = ReportingView()
        view.onChange = onChange
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        (uiView as? ReportingView)?.onChange = onChange
        (uiView as? ReportingView)?.report()
    }

    private final class ReportingView: UIView {
        var onChange: ((CGFloat) -> Void)?
        private var lastReportedTop: CGFloat = -1

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            report()
        }

        func report() {
            let top = window?.safeAreaInsets.top ?? safeAreaInsets.top
            guard top != lastReportedTop else { return }
            lastReportedTop = top
            DispatchQueue.main.async { [onChange] in
                onChange?(top)
            }
        }
    }
}

/// Forces the UIKit navigation bar hidden. SwiftUI's toolbar modifiers can still leave
/// extra top inset on iOS 18/26, especially when the parent stack is searchable.
private struct NavigationBarVisibilityController: UIViewControllerRepresentable {
    var isHidden: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.isBarHidden = isHidden
        uiViewController.apply()
    }

    final class Controller: UIViewController {
        var isBarHidden = true

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            apply()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            apply()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if isMovingFromParent {
                enclosingNavigationController?.setNavigationBarHidden(false, animated: animated)
            }
        }

        func apply() {
            guard let navigationController = enclosingNavigationController,
                  navigationController.isNavigationBarHidden != isBarHidden else { return }
            navigationController.setNavigationBarHidden(isBarHidden, animated: false)
        }

        private var enclosingNavigationController: UINavigationController? {
            if let navigationController { return navigationController }
            if let parentNav = parent?.navigationController { return parentNav }

            var responder: UIResponder? = view
            while let current = responder {
                if let navigationController = current as? UINavigationController {
                    return navigationController
                }
                if let viewController = current as? UIViewController,
                   let navigationController = viewController.navigationController {
                    return navigationController
                }
                responder = current.next
            }
            return nil
        }
    }
}

struct SolidIconButton: View {
    let systemName: String
    var size: CGFloat = AppSpacing.iconButtonSize
    var iconSize: Font = AppFonts.iconMedium
    var backgroundColor: Color = AppColors.surfaceLight
    var foregroundColor: Color = AppColors.textPrimary
    let action: () -> Void
    
    @State private var isPressed = false

    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            Image(systemName: systemName)
                .font(iconSize)
                .foregroundColor(foregroundColor)
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(backgroundColor)
                )
                .scaleEffect(isPressed ? 0.92 : 1.0)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(AppAnimations.quickSpring) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(AppAnimations.quickSpring) { isPressed = false }
                }
        )
        .accessibilityLabel(systemName)
    }
}

struct SolidCircleButton<Label: View>: View {
    var size: CGFloat = AppSpacing.iconButtonSize
    var backgroundColor: Color = AppColors.surfaceLight
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    
    @State private var isPressed = false

    var body: some View {
        Button {
            AppHaptics.light()
            action()
        } label: {
            label()
                .frame(width: size, height: size)
                .background(Circle().fill(backgroundColor))
                .scaleEffect(isPressed ? 0.92 : 1.0)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    withAnimation(AppAnimations.quickSpring) { isPressed = true }
                }
                .onEnded { _ in
                    withAnimation(AppAnimations.quickSpring) { isPressed = false }
                }
        )
    }
}
