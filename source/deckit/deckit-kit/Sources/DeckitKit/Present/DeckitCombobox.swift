//
//  DeckitCombobox.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A field with its candidates, as `ui.autocomplete` makes one: as the person types, `candidates` open under it in a
// listbox, a row of `row` each. Down and up step the candidate picked, up from the first back to what was typed;
// Return chooses the one picked, or tells `submit` the text where none is; Escape and a press outside close them, and
// a press on a row chooses it. The field reads as a `combobox` named by `label`, or its placeholder, `expanded` while
// its candidates are open, with its value, and the candidates as a `listbox` of the same name, as the page's reads.
public struct DeckitCombobox<Item, Key: Hashable, Row: View>: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var text: String
    @State private var active: Key?
    @State private var isOpen = false
    @State private var settled: String?
    @State private var id = UUID()
    private let candidates: [Item]
    private let key: KeyPath<Item, Key>
    private let label: String
    private let placeholder: String
    private let labelOf: (Item) -> String
    private let choose: (Item) -> Void
    private let submit: (String) -> Void
    private let row: (Item, Bool) -> Row

    public var body: some View {
        let token = look.token
        let name = label.isEmpty ? placeholder : label
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(DeckitToken.body.font)
            .foregroundStyle(token.text.color)
            .onSubmit { enter() }
            .onKeyPress(keys: [.downArrow, .upArrow, .escape]) { press in
                handle(press.key)
            }
            .onChange(of: text) { _, typed in
                isOpen = typed != settled && !typed.isEmpty
                active = nil
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.hover.color))
            .read(role: "combobox", name: name, states: states, value: text)
            .overlay {
                Color.clear
                    .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                        guard isShown else { return [] }
                        return [Presentation(id: id, anchor: anchor, content: AnyView(list(name)), close: close)]
                    }
                    .allowsHitTesting(false)
            }
    }

    // MARK: - Initializer
    public init(
        text: Binding<String>,
        candidates: [Item],
        key: KeyPath<Item, Key>,
        label: String = "",
        placeholder: String = "",
        labelOf: @escaping (Item) -> String,
        choose: @escaping (Item) -> Void,
        submit: @escaping (String) -> Void = { _ in },
        @ViewBuilder row: @escaping (Item, Bool) -> Row
    ) {
        _text = text
        self.candidates = candidates
        self.key = key
        self.label = label
        self.placeholder = placeholder
        self.labelOf = labelOf
        self.choose = choose
        self.submit = submit
        self.row = row
    }

    // MARK: - Public
    // The candidate a step `by` leaves picked from `active` among `keys`: down from none to the first and stopping at
    // the last, up from the first back to none.
    static func stepped(_ active: Key?, by step: Int, keys: [Key]) -> Key? {
        let index = active.flatMap { keys.firstIndex(of: $0) }
        guard step < 0 else {
            guard let index else { return keys.first }
            return keys[min(index + 1, keys.count - 1)]
        }
        guard let index, index > 0 else { return nil }
        return keys[index - 1]
    }

    // MARK: - Private
    private var isShown: Bool {
        isOpen && !candidates.isEmpty
    }

    private var states: [String] {
        [isShown ? "expanded" : "not expanded", "haspopup=listbox"]
    }

    private func list(_ name: String) -> some View {
        DeckitListbox(
            candidates,
            key: key,
            active: $active,
            name: name,
            label: labelOf,
            choose: { pick($0) },
            focuses: false
        ) { item, picked in
            row(item, picked)
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(look.token.elevated.color))
    }

    private func handle(_ key: KeyEquivalent) -> KeyPress.Result {
        switch key {
        case .escape:
            guard isShown else { return .ignored }
            close()
        case .downArrow:
            guard !candidates.isEmpty else { return .ignored }
            isOpen = true
            active = Self.stepped(active, by: 1, keys: candidates.map { $0[keyPath: self.key] })
        case .upArrow:
            guard isShown else { return .ignored }
            active = Self.stepped(active, by: -1, keys: candidates.map { $0[keyPath: self.key] })
        default:
            return .ignored
        }
        return .handled
    }

    private func enter() {
        if isShown, let picked = candidates.first(where: { $0[keyPath: key] == active }) {
            pick(picked)
        } else {
            settle()
            submit(text)
        }
    }

    private func pick(_ item: Item) {
        settled = labelOf(item)
        close()
        choose(item)
    }

    private func settle() {
        settled = text
        close()
    }

    private func close() {
        isOpen = false
        active = nil
    }
}
