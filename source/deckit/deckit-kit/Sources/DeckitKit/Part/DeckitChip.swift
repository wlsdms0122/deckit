//
//  DeckitChip.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A chip, as Settings' chip draws one: its words on a capsule, with a remove button after them where `remove` is
// given. Its words are read as text and the button as a `button` named "Remove <words>".
public struct DeckitChip: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let words: String
    private let remove: (() -> Void)?

    public var body: some View {
        let token = look.token
        HStack(spacing: 4) {
            DeckitText(words)
                .lineLimit(1)
            if let remove {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(token.muted.color)
                }
                .buttonStyle(.plain)
                .read(role: "button", name: "Remove \(words)")
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 20)
        .background(Capsule().fill(token.fill.color))
    }

    // MARK: - Initializer
    public init(_ words: String, remove: (() -> Void)? = nil) {
        self.words = words
        self.remove = remove
    }
}
