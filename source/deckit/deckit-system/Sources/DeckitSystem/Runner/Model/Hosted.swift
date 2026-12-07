//
//  Hosted.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// A run a transport connection from outside hosts: the connection as its page, and its latest run.
@MainActor
final class Hosted {
    // MARK: - Property
    let page: any Page
    var run: ModRun?

    // MARK: - Initializer
    init(page: any Page) {
        self.page = page
    }

    // MARK: - Public
    // MARK: - Private
}
