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
    // The text kept under `key` in the web's local storage of the mod's pages, nil for none.
    func value(of mod: String, key: String) async throws -> String?
    // Keeps `text` under `key` in the web's local storage of the mod's pages, none for nil; refused QUOTA_EXCEEDED
    // once it has no room for it.
    func setValue(of mod: String, key: String, text: String?) async throws
}
