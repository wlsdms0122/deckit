//
//  ReadParts.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The parts a surface's content marks to be read, in the order its views list them.
struct ReadParts: PreferenceKey {
    // MARK: - Property
    static let defaultValue: [ReadPart] = []

    // MARK: - Public
    static func reduce(value: inout [ReadPart], nextValue: () -> [ReadPart]) {
        value.append(contentsOf: nextValue())
    }
}
