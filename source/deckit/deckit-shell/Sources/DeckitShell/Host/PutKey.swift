//
//  PutKey.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page a key was put into and the source it was put for.
final class PutKey {
    // MARK: - Property
    weak var page: (any HostPage)?
    let source: String

    // MARK: - Initializer
    init(page: any HostPage, source: String) {
        self.page = page
        self.source = source
    }
}
