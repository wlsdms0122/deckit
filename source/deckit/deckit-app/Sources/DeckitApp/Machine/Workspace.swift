//
//  Workspace.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitSystem

// The machine's workspace opening addresses and files in the apps that open them.
@MainActor
final class Workspace: MachineOpening {
    // MARK: - Public
    func open(web address: String, activates: Bool) async throws {
        try await open(try Self.url(address), activates: activates)
    }

    func open(file path: String, activates: Bool) async throws {
        try await open(URL(fileURLWithPath: path), activates: activates)
    }

    func app(for address: String) -> String {
        guard let url = URL(string: address), let app = NSWorkspace.shared.urlForApplication(toOpen: url) else {
            return ""
        }
        let name = FileManager.default.displayName(atPath: app.path)

        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    func open(app address: String) async throws {
        try await open(try Self.url(address), activates: true)
    }

    // MARK: - Private
    private static func url(_ address: String) throws -> URL {
        guard let url = URL(string: address), url.scheme != nil else { throw CallError("\(address) is no address") }

        return url
    }

    private func open(_ url: URL, activates: Bool) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = activates
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            NSWorkspace.shared.open(url, configuration: configuration) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}
