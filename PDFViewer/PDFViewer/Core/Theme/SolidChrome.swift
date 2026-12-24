//
//  SolidChrome.swift
//  PDFViewer
//
//  Opaque bars and sheets. Only floating controls use glass: see FloatingChrome.swift.
//

import SwiftUI
import UIKit

enum SolidChrome {
    static func configureAppearance() {
        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = UIColor(AppColors.ground)
        navigationAppearance.shadowColor = UIColor.separator

        let navigationBar = UINavigationBar.appearance()
        navigationBar.isTranslucent = false
        navigationBar.standardAppearance = navigationAppearance
        // No line under the bar until something scrolls behind it.
        let topAppearance = navigationAppearance.copy()
        topAppearance.shadowColor = .clear
        navigationBar.scrollEdgeAppearance = topAppearance
        navigationBar.compactAppearance = navigationAppearance

        let searchAppearance = UISearchBar.appearance()
        searchAppearance.searchBarStyle = .minimal
        searchAppearance.backgroundImage = UIImage()
        searchAppearance.scopeBarBackgroundImage = UIImage()
    }
}

extension View {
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

    /// Standard screen background. Fills the screen even when the content is smaller.
    func appScreenBackground() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.ground.ignoresSafeArea())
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
