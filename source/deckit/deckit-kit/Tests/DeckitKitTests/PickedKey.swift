//
//  PickedKey.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import Observation

// The key a listbox under test has picked.
@MainActor
@Observable
final class PickedKey {
    // MARK: - Property
    var key: String?
}
