//
//  Sandbox.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deckit

// A mod's sandbox: the page it runs in, its latest run, whether its page is loading by itself or has just loaded by
// itself, and how many lifecycles its latest run stacks, as its page said.
@MainActor
final class Sandbox {
    // MARK: - Property
    let mod: Mod
    let granted: [String]
    var page: any Page
    var run: ModRun?
    var loadedItself = false
    var lifecycles = 1

    // MARK: - Initializer
    init(mod: Mod, granted: [String], page: any Page) {
        self.mod = mod
        self.granted = granted
        self.page = page
    }

    // MARK: - Public
    // MARK: - Private
}
