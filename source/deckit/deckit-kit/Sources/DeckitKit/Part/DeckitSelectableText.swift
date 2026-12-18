//
//  DeckitSelectableText.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// Words a person can select and copy, as `ui.selectable` makes them, in the kit's body type. They are read as text.
public struct DeckitSelectableText: View {
    // MARK: - Property
    private let words: String

    public var body: some View {
        DeckitText(words)
            .textSelection(.enabled)
    }

    // MARK: - Initializer
    public init(_ words: String) {
        self.words = words
    }
}
