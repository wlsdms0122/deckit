//
//  PageOwner.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// The mod whose window content or web page a page is, `web` whether it is a web page.
public struct PageOwner: Equatable, Sendable {
    // MARK: - Property
    public let mod: String
    public let web: Bool

    // MARK: - Initializer
    public init(mod: String, web: Bool) {
        self.mod = mod
        self.web = web
    }
}
