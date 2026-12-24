//
//  ReadingMode.swift
//  PDFViewer
//
//  Created by Habibur Rahman on 18/5/25.
//

import SwiftUI

enum ReadingMode: String, CaseIterable, Identifiable {
    case normal
    case sepia
    case eyeComfort
    case night

    var id: String { rawValue }

    static var saved: ReadingMode {
        ReadingMode(rawValue: UserDefaultsHelper.shared.savedReadingMode ?? "") ?? .normal
    }

    var title: String {
        switch self {
        case .normal: return AppStrings.ReadingMode.normal
        case .sepia: return AppStrings.ReadingMode.sepia
        case .eyeComfort: return AppStrings.ReadingMode.eyeComfort
        case .night: return AppStrings.ReadingMode.night
        }
    }

    /// Color of the page itself.
    var paper: UIColor {
        switch self {
        case .normal: return .white
        case .sepia: return UIColor(red: 0.961, green: 0.918, blue: 0.835, alpha: 1)
        case .eyeComfort: return UIColor(red: 0.973, green: 0.957, blue: 0.792, alpha: 1)
        case .night: return UIColor(red: 0.098, green: 0.106, blue: 0.157, alpha: 1)
        }
    }

    /// Color of the text on it.
    var ink: UIColor {
        self == .night ? UIColor(red: 0.91, green: 0.918, blue: 0.957, alpha: 1) : UIColor(red: 0.082, green: 0.09, blue: 0.169, alpha: 1)
    }

    /// Color around the pages.
    var surroundings: UIColor {
        switch self {
        case .normal: return UIColor(AppColors.ground)
        case .sepia: return UIColor(red: 0.914, green: 0.863, blue: 0.769, alpha: 1)
        case .eyeComfort: return UIColor(red: 0.929, green: 0.906, blue: 0.718, alpha: 1)
        case .night: return UIColor(red: 0.055, green: 0.059, blue: 0.11, alpha: 1)
        }
    }
}
