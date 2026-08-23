//
//  AIFeatureState.swift
//  PDFViewer
//

import Foundation

enum AIFeatureState<Value: Equatable>: Equatable {
    case idle
    case preparing
    case retrieving
    case generating
    case success(Value)
    case empty
    case unavailable
    case unsupported
    case cancelled
    case error(String)

    var isLoading: Bool {
        switch self {
        case .preparing, .retrieving, .generating:
            return true
        default:
            return false
        }
    }

    var userMessage: String? {
        switch self {
        case .preparing:
            return AppStrings.AI.preparing
        case .retrieving:
            return AppStrings.AI.retrieving
        case .generating:
            return AppStrings.AI.generating
        case .unavailable:
            return AppStrings.AI.unavailable
        case .unsupported:
            return AppStrings.AI.unsupported
        case .error(let message):
            return message
        case .empty:
            return AppStrings.AI.emptySelection
        default:
            return nil
        }
    }
}
