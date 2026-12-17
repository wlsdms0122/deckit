//
//  OpenFlag.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import Observation

// Whether a menu under test is open.
@MainActor
@Observable
final class OpenFlag {
    // MARK: - Property
    var isOpen = false
}
