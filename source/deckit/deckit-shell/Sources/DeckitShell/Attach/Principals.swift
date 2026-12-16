//
//  Principals.swift
//  DeckitShell
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import DeckitSystem

// The principal of a page, a web one or not, as the passage knows it once the shell's channels are bound: nil before
// and for a page that runs none.
@MainActor
final class Principals {
    // MARK: - Property
    var channels: LayerChannels?

    // MARK: - Public
    func of(_ page: any Page) -> String? {
        channels?.principal(of: page)
    }
}
