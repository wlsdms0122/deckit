//
//  ContentOverlay.swift
//  DeckitShell
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// The content of a window whose page lays none of its own, and its overlay, drawn as that content is, made once.
@MainActor
public struct ContentOverlay {
    // MARK: - Property
    public let content: AnyObject
    public let open: () -> any OverlaySurface

    // MARK: - Initializer
    public init(content: AnyObject, open: @escaping () -> any OverlaySurface) {
        self.content = content
        self.open = open
    }
}
