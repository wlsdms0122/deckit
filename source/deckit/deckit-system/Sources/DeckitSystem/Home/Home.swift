//
//  Home.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// Deckit's folder, and its log folder in it. Where in it the core keeps what it keeps, the core answers.
public struct Home: Sendable {
    // MARK: - Property
    public let folder: URL
    public let logs: URL

    // MARK: - Initializer
    // `folder` where one is given; otherwise ~/.config/<id> in `user`, the person's home folder, and not where the app
    // keeps its own: an app that updates can be reinstalled under it.
    public init(folder: URL?, id: String, user: URL) {
        self.folder = folder ?? user.appending(path: ".config", directoryHint: .isDirectory)
            .appending(path: id, directoryHint: .isDirectory)
        logs = self.folder.appending(path: "logs", directoryHint: .isDirectory)
    }

    // MARK: - Public
    // MARK: - Private
}
