//
//  DocumentFiles.swift
//  PDFViewer
//
//  What Ask and Search keep about a document: its text and its summaries. All of it
//  can be made again, so it stays out of the library database and out of backups.
//

import CryptoKit
import Foundation

struct SavedText: Codable, Equatable {
    static let currentVersion = 1
    var version = SavedText.currentVersion
    var fingerprint: String
    var pageCount: Int
    var pages: [PageText]
    /// Scanned pages that still have to be read.
    var waiting: Set<Int>
}

struct SavedSummaries: Codable, Equatable {
    struct Summary: Codable, Equatable {
        var text: String
        var place: ModelPlace
    }

    static let currentVersion = 1
    var version = SavedSummaries.currentVersion
    var fingerprint: String
    /// Finished summaries, by what they are about.
    var finished: [String: Summary] = [:]
    /// Parts of longer summaries, by their text, so a stopped one can go on.
    var parts: [String: String] = [:]
}

struct DocumentFiles: Sendable {
    static let shared = DocumentFiles(
        directory: URL.applicationSupportDirectory.appending(path: "DocumentText", directoryHint: .isDirectory)
    )

    let directory: URL

    func text(for documentID: String) -> SavedText? {
        let saved: SavedText? = read("text.json", for: documentID)
        return saved?.version == SavedText.currentVersion ? saved : nil
    }

    func save(_ text: SavedText, for documentID: String) { write(text, to: "text.json", for: documentID) }

    func summaries(for documentID: String) -> SavedSummaries? {
        let saved: SavedSummaries? = read("summaries.json", for: documentID)
        return saved?.version == SavedSummaries.currentVersion ? saved : nil
    }

    func save(_ summaries: SavedSummaries, for documentID: String) { write(summaries, to: "summaries.json", for: documentID) }

    func delete(_ documentID: String) { try? FileManager.default.removeItem(at: folder(for: documentID)) }

    /// Document keys can be paths, which don't work as file names.
    func folder(for documentID: String) -> URL {
        let name = SHA256.hash(data: Data(documentID.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appending(path: name, directoryHint: .isDirectory)
    }

    private func read<Value: Decodable>(_ file: String, for documentID: String) -> Value? {
        guard let data = try? Data(contentsOf: folder(for: documentID).appending(path: file)) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    private func write(_ value: some Encodable, to file: String, for documentID: String) {
        let folder = folder(for: documentID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var directory = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)
        try? JSONEncoder().encode(value).write(to: folder.appending(path: file), options: .atomic)
    }

    /// Notices when a document's file was replaced by another one. Only reads both ends of it.
    static func fingerprint(of url: URL) -> String? {
        guard let file = try? FileHandle(forReadingFrom: url), let size = try? file.seekToEnd() else { return nil }
        defer { try? file.close() }
        let length = 64 * 1024
        var hash = SHA256()
        for offset in [0, size > UInt64(length) ? size - UInt64(length) : 0] {
            guard (try? file.seek(toOffset: offset)) != nil, let data = try? file.read(upToCount: length) else { return nil }
            hash.update(data: data)
        }
        return "\(size)-" + hash.finalize().prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}
