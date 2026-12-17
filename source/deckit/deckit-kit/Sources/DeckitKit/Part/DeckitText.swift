//
//  DeckitText.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// Words drawn as `Text` draws them, read by a seat as a `text` part, as a page's reader reads the text an element
// holds: a line with its words, under the part it is in, with no ref and no state.
public struct DeckitText: View {
    // MARK: - Property
    private let words: String

    public var body: some View {
        Text(words)
            .read(role: SurfaceReading.text, name: words)
    }

    // MARK: - Initializer
    public init(_ words: String) {
        self.words = words
    }
}
