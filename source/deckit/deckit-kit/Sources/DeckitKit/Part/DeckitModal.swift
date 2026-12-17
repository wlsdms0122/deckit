//
//  DeckitModal.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A card that fills the window it is in, as `ui.modal({ chrome: false, align: 'fill', glass })` floats one: the float
// room in from the window's edges, at the float radius, casting its shadow, on glass, the material under it and the
// look's glass colour over that. It holds every press, and reads as a `dialog` named `name`, as the page's modal does.
public struct DeckitModal<Content: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let name: String
    private let content: Content

    public var body: some View {
        let token = look.token
        let shape = RoundedRectangle(cornerRadius: DeckitToken.floatRadius, style: .continuous)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                ZStack {
                    GlassMaterial()
                    token.glassColour.color
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(token.hover.color, lineWidth: 1))
            .contentShape(shape)
            .shadow(color: .black.opacity(0.14), radius: 12, y: 8)
            .read(role: "dialog", name: name)
            .padding(DeckitToken.floatRoom)
    }

    // MARK: - Initializer
    public init(name: String = "", @ViewBuilder content: () -> Content) {
        self.name = name
        self.content = content()
    }

    // MARK: - Public
    // The window's height that shows a card `card` tall: the card and the float room over and under it.
    public static func windowHeight(card: Double) -> Double {
        card + DeckitToken.floatRoom * 2
    }
}
