//
//  AppAnimations.swift
//  PDFViewer
//
//  Centralized animation tokens and transitions.
//

import SwiftUI

enum AppAnimations {
    // MARK: - Durations
    
    static let fast: Double = 0.2
    static let normal: Double = 0.3
    static let slow: Double = 0.5
    static let splashHold: Double = 1.6
    
    // MARK: - Springs
    
    static var quickSpring: Animation {
        .spring(response: 0.25, dampingFraction: 0.85)
    }
    
    static var smoothSpring: Animation {
        .spring(response: 0.35, dampingFraction: 0.82)
    }
    
    static var bouncySpring: Animation {
        .spring(response: 0.4, dampingFraction: 0.72)
    }
    
    static var modalSpring: Animation {
        .spring(response: 0.3, dampingFraction: 0.8)
    }
    
    // MARK: - Easing
    
    static var easeFast: Animation {
        .easeInOut(duration: fast)
    }
    
    static var easeNormal: Animation {
        .easeInOut(duration: normal)
    }
    
    // MARK: - Transitions
    
    static var fadeScale: AnyTransition {
        .scale(scale: 0.92).combined(with: .opacity)
    }
    
    static var slideUp: AnyTransition {
        .move(edge: .bottom).combined(with: .opacity)
    }
    
    static var slideFromLeading: AnyTransition {
        .move(edge: .leading).combined(with: .opacity)
    }
    
    static var slideFromTrailing: AnyTransition {
        .move(edge: .trailing).combined(with: .opacity)
    }
}

// MARK: - Press Animation Modifier

struct AppPressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(AppAnimations.quickSpring, value: configuration.isPressed)
    }
}

extension View {
    func appPressable() -> some View {
        buttonStyle(AppPressableStyle())
    }
}
