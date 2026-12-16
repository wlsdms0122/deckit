//
//  WebMaker.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Network
import Testing
import Deck
import Deckit
import DeckitSystem
import DeckitWire
@testable import DeckitWeb
@testable import DeckitNative

// Makes a page for each web mod, keeping which mods it was asked for: a stand-in for a mod `standing` names, exporting
// what it maps the mod to, and a page that never loads for any other.
@MainActor
final class WebMaker: PageMaker {
    var standing: [String: JSONValue] = [:]
    private(set) var asked: [String] = []
    private(set) var pages: [String: StandIn] = [:]

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        asked.append(id)
        guard let exports = standing[id] else { return Unloaded() }
        let page = StandIn(own: id, exports: exports)
        pages[id] = page
        return page
    }
}
