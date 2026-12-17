//
//  DeckitRow.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A row of a list, as `ui.row` draws one: its words in the body type, washed under the pointer, `glyph` leading it
// in `muted` and in the row's own ink while it is chosen. `active` marks it chosen, washed as selected, which
// `read(role:name:states:)` tells as `selected`, as the page's row tells it.
public struct DeckitRow<Glyph: View, Label: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @State private var isHovered = false
    private let size: RowSize
    private let active: Bool
    private let glyph: Glyph
    private let label: Label

    public var body: some View {
        let token = look.token
        let wash = active ? token.selected.color : isHovered ? token.hover.color : .clear
        HStack(spacing: size.gap) {
            glyph.foregroundStyle(active ? token.text.color : token.muted.color)
            label
        }
        .font(DeckitToken.body.font)
        .foregroundStyle(token.text.color)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: size.height, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(wash))
        .contentShape(Rectangle())
        .onHover { hovered in isHovered = hovered }
        .animation(DeckitToken.press.animation, value: wash)
    }

    // MARK: - Initializer
    public init(
        size: RowSize = .medium,
        active: Bool = false,
        @ViewBuilder glyph: () -> Glyph,
        @ViewBuilder label: () -> Label
    ) {
        self.size = size
        self.active = active
        self.glyph = glyph()
        self.label = label()
    }

    // MARK: - Public
    // The row read by a seat as a part of `role` named `name`, with `states` and `selected` while it is chosen.
    public func read(role: String, name: String, states: [String] = []) -> some View {
        modifier(ReadModifier(role: role, name: name, states: states + (active ? ["selected"] : [])))
    }
}

extension DeckitRow where Glyph == EmptyView {
    // MARK: - Initializer
    // A row with no glyph.
    public init(size: RowSize = .medium, active: Bool = false, @ViewBuilder label: () -> Label) {
        self.init(size: size, active: active, glyph: { EmptyView() }, label: label)
    }
}

extension DeckitRow where Label == DeckitText {
    // MARK: - Initializer
    // A row of `words`, read as its part's `text`, as the page's row reads its words.
    public init(_ words: String, size: RowSize = .medium, active: Bool = false, @ViewBuilder glyph: () -> Glyph) {
        self.init(size: size, active: active, glyph: glyph, label: { DeckitText(words) })
    }
}

extension DeckitRow where Glyph == EmptyView, Label == DeckitText {
    // MARK: - Initializer
    // A row of `words` with no glyph.
    public init(_ words: String, size: RowSize = .medium, active: Bool = false) {
        self.init(size: size, active: active, glyph: { EmptyView() }, label: { DeckitText(words) })
    }
}
