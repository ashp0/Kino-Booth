//
//  APIResponseCache.swift
//  Kino Booth
//
//  Created by Codex on 2026-04-22.
//

import CryptoKit
import Foundation

actor APIResponseCache {
    static let shared = APIResponseCache()

    private let directoryURL: URL
    private let fileManager = FileManager.default
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private init() {
        let cachesDirectory = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        directoryURL = cachesDirectory.appendingPathComponent("KinoBoothAPICache", isDirectory: true)

        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    func cachedData(for key: String) -> Data? {
        let fileURL = directoryURL.appendingPathComponent(fileName(for: key))
        guard let data = try? Data(contentsOf: fileURL),
              let entry = try? decoder.decode(CacheEntry.self, from: data) else {
            return nil
        }

        guard entry.expiresAt > Date() else {
            try? fileManager.removeItem(at: fileURL)
            return nil
        }

        return entry.payload
    }

    func store(_ payload: Data, for key: String, ttl: TimeInterval) {
        let entry = CacheEntry(expiresAt: Date().addingTimeInterval(ttl), payload: payload)
        guard let encoded = try? encoder.encode(entry) else { return }

        let fileURL = directoryURL.appendingPathComponent(fileName(for: key))
        try? encoded.write(to: fileURL, options: .atomic)
    }

    private func fileName(for key: String) -> String {
        let digest = SHA256.hash(data: Data(key.utf8))
        return digest.map { String(format: "%02x", $0) }.joined() + ".json"
    }
}

private struct CacheEntry: Codable, Sendable {
    let expiresAt: Date
    let payload: Data
}
