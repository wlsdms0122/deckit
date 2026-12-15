//
//  PutKey.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page a key was put into, the view it was put into, the source it was put for, and what is done with it where that
// page does not take it.
final class PutKey {
    // MARK: - Property
    weak var page: (any HostPage)?
    weak var view: NSView?
    let source: String
    let otherwise: (NSEvent) -> Void

    // MARK: - Initializer
    init(page: any HostPage, view: NSView?, source: String, otherwise: @escaping (NSEvent) -> Void) {
        self.page = page
        self.view = view
        self.source = source
        self.otherwise = otherwise
    }
}
