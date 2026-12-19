//
//  AnchorWidth.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import Combine

// The width of the first anchored view of `AnchoredRow`, changed by a test.
@MainActor
final class AnchorWidth: ObservableObject {
    // MARK: - Property
    @Published var width: Double = 40
}
