//
//  Frameworks.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// What the layers hand a native mod's start beside its handle: `web` where the app puts the web engine on deckit.
@MainActor
public struct Frameworks {
    // MARK: - Property
    public let web: WebHandle?

    // MARK: - Initializer
    init(web: WebHandle?) {
        self.web = web
    }

    // MARK: - Public
    // MARK: - Private
}
