//
//  CloudAvailabilityService.swift
//  PDFViewer
//
//  Step 1 — Foundation & Availability.
//  Detects whether the user's iCloud Drive is usable and resolves the
//  app's ubiquity container "Documents" directory (the visible "PDF Reader"
//  folder in the Files app). Purely additive: nothing here changes existing
//  behavior, and if iCloud is unavailable every consumer simply gets `nil`.
//

import Combine
import Foundation

/// Resolves and caches the iCloud Drive ubiquity container for the app and
/// tracks whether the user is signed into iCloud.
///
/// Thread-safety: `currentDocumentsURL()` performs a **blocking** file-system
/// call and must be invoked off the main thread (the sync engine always calls
/// it from a background queue). The result is cached until the iCloud identity
/// changes.
final class CloudAvailabilityService: ObservableObject {

    static let shared = CloudAvailabilityService()

    /// Must match the container declared in the target's iCloud capability and
    /// the `NSUbiquitousContainers` key in Info.plist.
    static let containerIdentifier = "iCloud.com.habiburrahmanovie.PDFViewer"

    /// Human-visible folder name shown under iCloud Drive in the Files app.
    static let visibleFolderName = "PDF Reader"

    /// `true` when the device is signed into an iCloud account. Fast + main-safe.
    @Published private(set) var isSignedIn: Bool

    private let lock = NSLock()
    private var cachedDocumentsURL: URL?
    private var didResolve = false

    private init() {
        isSignedIn = FileManager.default.ubiquityIdentityToken != nil

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(identityDidChange),
            name: .NSUbiquityIdentityDidChange,
            object: nil
        )

        // Warm the container cache off the main thread so the first real
        // operation doesn't pay the blocking resolution cost.
        DispatchQueue.global(qos: .utility).async { [weak self] in
            _ = self?.currentDocumentsURL()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// Quick availability check safe to call from the main thread / SwiftUI.
    /// Reflects only iCloud sign-in; the actual container may still be
    /// unresolved until `currentDocumentsURL()` runs. Consumers that need to
    /// perform I/O should treat a `nil` from `currentDocumentsURL()` as the
    /// authoritative "unavailable" signal.
    var isAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    /// Resolves the ubiquity container's `Documents` directory, creating it if
    /// necessary. Returns `nil` when iCloud is unavailable (not signed in, the
    /// capability/container isn't provisioned yet, etc.).
    ///
    /// - Warning: Blocking. Call from a background thread only.
    func currentDocumentsURL() -> URL? {
        lock.lock()
        if didResolve {
            let cached = cachedDocumentsURL
            lock.unlock()
            return cached
        }
        lock.unlock()

        var documents: URL?
        if let container = FileManager.default.url(forUbiquityContainerIdentifier: Self.containerIdentifier) {
            let candidate = container.appendingPathComponent("Documents", isDirectory: true)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                try? FileManager.default.createDirectory(at: candidate, withIntermediateDirectories: true)
            }
            documents = candidate
        }

        lock.lock()
        cachedDocumentsURL = documents
        didResolve = true
        lock.unlock()
        return documents
    }

    @objc private func identityDidChange() {
        lock.lock()
        cachedDocumentsURL = nil
        didResolve = false
        lock.unlock()

        let signedIn = FileManager.default.ubiquityIdentityToken != nil
        DispatchQueue.main.async { [weak self] in
            self?.isSignedIn = signedIn
        }

        // Re-warm the cache off main.
        DispatchQueue.global(qos: .utility).async { [weak self] in
            _ = self?.currentDocumentsURL()
        }
    }
}
