//
//  PageStorage.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation

// What a mod's pages stored, the web's storage, as the engine keeps it apart for each mod.
@MainActor
public protocol PageStorage: AnyObject {
    // How many items the mod's pages keep in the web's local storage.
    func count(of mod: String) async throws -> Int
    // What the mod's pages stored, taken.
    func clear(of mod: String) async throws
}
