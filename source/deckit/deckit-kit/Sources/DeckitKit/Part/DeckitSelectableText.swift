//
//  DeckitSelectableText.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// Words a person can select and copy, as `ui.selectable` makes them, in the kit's body type. They are read as text
// a person can select.
public struct DeckitSelectableText: View {
    // MARK: - Property
    private let words: String

    public var body: some View {
        Text(words)
            .textSelection(.enabled)
            .read(role: SurfaceReading.text, name: words, states: [SurfaceReading.selectable])
    }

    // MARK: - Initializer
    public init(_ words: String) {
        self.words = words
    }
}
