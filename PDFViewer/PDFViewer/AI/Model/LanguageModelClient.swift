//
//  LanguageModelClient.swift
//  PDFViewer
//
//  What the app needs from a language model. Apple's model on the device, Apple's
//  cloud model and the fake one in the tests all look like this.
//

import Foundation

/// Where an answer was made.
enum ModelPlace: String, Codable, Sendable {
    case device, cloud
}

struct ModelRequest: Equatable, Sendable {
    var instructions: String
    var prompt: String
    /// Room kept free for the reply.
    var longestReply: Int
}

/// Every call starts from nothing: no call can fill up the next one.
/// The stream gives everything written so far, not only the new words.
protocol LanguageModelClient: Sendable {
    var place: ModelPlace { get }
    func status() -> AIAvailabilityStatus
    /// How much the model can handle at once: instructions, question, text and reply together.
    func contextSize() async -> Int
    /// Nil when the model can't count, which is the case before iOS 26.4.
    func tokenCount(_ text: String) async -> Int?
    func supports(_ language: Locale.Language) async -> Bool
    func text(_ request: ModelRequest) -> AsyncThrowingStream<String, Error>
}

extension LanguageModelClient {
    /// Waits for the whole text.
    func fullText(_ request: ModelRequest) async throws -> String {
        var text = ""
        for try await part in self.text(request) { text = part }
        try Task.checkCancellation()
        return text
    }
}

/// Picks the model, and goes back to the device when the cloud can't answer.
struct ModelChooser: Sendable {
    let device: any LanguageModelClient
    var cloud: (any LanguageModelClient)?
    var wantsCloud: @Sendable () -> Bool = { false }

    var status: AIAvailabilityStatus { device.status() }

    func run<Result>(_ work: (any LanguageModelClient) async throws -> Result) async throws -> Result {
        let status = device.status()
        guard status.isAvailable else { throw AIError.unavailable(status) }
        do {
            if wantsCloud(), let cloud, cloud.status().isAvailable {
                do { return try await work(cloud) } catch AIError.cloudUnavailable {}
            }
            return try await work(device)
        } catch {
            throw AIError(error)
        }
    }
}
