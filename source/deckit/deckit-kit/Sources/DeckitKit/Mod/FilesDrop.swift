//
//  FilesDrop.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit

// The files a drop on a view hands on: the paths the shell answers it dropped, as the web's `shell.dropDestination`
// asks them, else the file URLs the drop carries.
@MainActor
final class FilesDrop {
    // MARK: - Property
    private let paths: () async throws -> [String]
    private let dropped: ([String]) -> Void

    // MARK: - Initializer
    init(paths: @escaping () async throws -> [String], dropped: @escaping ([String]) -> Void) {
        self.paths = paths
        self.dropped = dropped
    }

    // MARK: - Public
    // Whether the drop of `providers` is taken; its paths are handed on once known.
    func take(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty else { return false }
        Task { @MainActor in
            let found = await resolve(providers)
            if !found.isEmpty { dropped(found) }
        }
        return true
    }

    // The paths of files a drag the shell carries dropped on the view, handed on.
    func hand(_ paths: [String]) {
        if !paths.isEmpty { dropped(paths) }
    }

    // The paths the shell answers, or where it answers none, the paths of the file URLs `providers` carry.
    func resolve(_ providers: [NSItemProvider]) async -> [String] {
        if let answered = try? await paths(), !answered.isEmpty { return answered }
        var carried: [String] = []
        for provider in providers {
            if let path = await Self.path(provider) { carried.append(path) }
        }
        return carried
    }

    // MARK: - Private
    private static func path(_ provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                continuation.resume(returning: url?.isFileURL == true ? url?.path : nil)
            }
        }
    }
}
