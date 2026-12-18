//
//  NamesBoard.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The names a test's surface lays, one button each, in the order they are held.
@MainActor
final class NamesBoard: ObservableObject {
    // MARK: - Property
    @Published var names: [String]

    // MARK: - Initializer
    init(_ names: [String]) {
        self.names = names
    }
}
