//
//  AppleModelClient.swift
//  PDFViewer
//
//  The only code that talks to Apple's models.
//

import Foundation

extension ModelChooser {
    static let live = ModelChooser(device: deviceModel, cloud: cloudModel, wantsCloud: { CloudModel.isOn })

    private static var deviceModel: any LanguageModelClient {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) { return AppleModelClient() }
        #endif
        return MissingModelClient()
    }

    private static var cloudModel: (any LanguageModelClient)? {
        #if canImport(FoundationModels)
        // Not even created before Apple has approved the app.
        if CloudModel.isApproved, #available(iOS 27.0, macOS 27.0, *) { return AppleCloudModelClient() }
        #endif
        return nil
    }
}

/// Devices without Apple Intelligence.
struct MissingModelClient: LanguageModelClient {
    let place = ModelPlace.device
    func status() -> AIAvailabilityStatus { .unsupported }
    func contextSize() async -> Int { 0 }
    func tokenCount(_ text: String) async -> Int? { nil }
    func supports(_ language: Locale.Language) async -> Bool { false }
    func text(_ request: ModelRequest) -> AsyncThrowingStream<String, Error> { .init { $0.finish(throwing: AIError.unavailable(.unsupported)) } }
}

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, *)
struct AppleModelClient: LanguageModelClient {
    let place = ModelPlace.device

    func status() -> AIAvailabilityStatus { FoundationModelsAvailabilityChecker.currentStatus }

    func contextSize() async -> Int { SystemLanguageModel.default.contextSize }

    func tokenCount(_ text: String) async -> Int? {
        guard #available(iOS 26.4, macOS 26.4, *) else { return nil }
        return try? await SystemLanguageModel.default.tokenCount(for: text)
    }

    func supports(_ language: Locale.Language) async -> Bool {
        SystemLanguageModel.default.supportsLocale(Locale(identifier: language.minimalIdentifier))
    }

    /// Apple's setting for working with text people already have. Without it, a crime novel is often refused.
    func text(_ request: ModelRequest) -> AsyncThrowingStream<String, Error> {
        reply(to: request) {
            LanguageModelSession(model: SystemLanguageModel(guardrails: .permissiveContentTransformations), instructions: request.instructions)
        }
    }
}

/// Apple's larger model, on Apple's servers. Needs an entitlement that Apple grants per app.
@available(iOS 27.0, macOS 27.0, *)
struct AppleCloudModelClient: LanguageModelClient {
    let place = ModelPlace.cloud
    private let model = PrivateCloudComputeLanguageModel()

    func status() -> AIAvailabilityStatus {
        guard case .available = model.availability else { return .unavailable(.unknown) }
        if case .limitReached = model.quotaUsage.status { return .unavailable(.unknown) }
        return .available
    }

    func contextSize() async -> Int { (try? await model.contextSize) ?? 32_000 }
    func tokenCount(_ text: String) async -> Int? { nil }

    func supports(_ language: Locale.Language) async -> Bool {
        (try? await model.supportsLocale(Locale(identifier: language.minimalIdentifier))) ?? false
    }

    func text(_ request: ModelRequest) -> AsyncThrowingStream<String, Error> {
        reply(to: request) { LanguageModelSession(model: model, instructions: request.instructions) }
    }
}

/// Streams one reply from a new session. Dropping the stream stops the model.
@available(iOS 26.0, macOS 26.0, *)
private func reply(to request: ModelRequest, in session: @escaping @Sendable () -> LanguageModelSession) -> AsyncThrowingStream<String, Error> {
    // The same question gets the same answer.
    let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: request.longestReply)
    return AsyncThrowingStream { continuation in
        let task = Task {
            do {
                for try await part in session().streamResponse(to: request.prompt.withoutControlCharacters, options: options) { continuation.yield(part.content) }
                continuation.finish()
            } catch {
                continuation.finish(throwing: AIError(error))
            }
        }
        continuation.onTermination = { _ in task.cancel() }
    }
}
#endif
