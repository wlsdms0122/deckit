//
//  DeckitColorModal.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A modal to pick a colour, as `ui.colorPicker` opens one: a card on glass read as a `dialog` named `title`, its title
// as a heading over a `DeckitColorPicker` starting at `colour`, and the buttons `Cancel` and `Use colour`, the last
// handing `pick` the colour picked, the first calling `cancel`.
public struct DeckitColorModal: View {
    // MARK: - Property
    @State private var colour: PickedColour
    private let title: String
    private let pick: (PickedColour) -> Void
    private let cancel: () -> Void

    public var body: some View {
        DeckitModal(name: title) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .read(role: "heading", name: title)
                DeckitColorPicker(colour: $colour)
                HStack {
                    Spacer()
                    DeckitButton("Cancel") { cancel() }
                    DeckitButton("Use colour", variant: .primary) { pick(colour) }
                }
            }
            .padding(20)
        }
    }

    // MARK: - Initializer
    public init(
        title: String = "Pick a colour",
        colour: PickedColour,
        pick: @escaping (PickedColour) -> Void,
        cancel: @escaping () -> Void = {}
    ) {
        _colour = State(initialValue: colour)
        self.title = title
        self.pick = pick
        self.cancel = cancel
    }
}
