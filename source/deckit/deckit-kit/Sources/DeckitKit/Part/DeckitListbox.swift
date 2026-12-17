//
//  DeckitListbox.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The kit's listbox, as `ui.listbox` makes one: a row of `row` for each item, one of them picked, the item whose key is
// `active`. A press on a row, a seat's too, picks it and takes the focus; while it holds the focus, the arrows step the
// pick, Home and End take the first and last, and Return chooses the one picked. It reads as a `listbox` named `name`,
// each row an `option` named by `label` and `selected` while it is picked, as the page's listbox reads.
public struct DeckitListbox<Item, Key: Hashable, Row: View>: View {
    // MARK: - Property
    @Binding private var active: Key?
    @FocusState private var isFocused: Bool
    private let items: [Item]
    private let key: KeyPath<Item, Key>
    private let name: String
    private let label: (Item) -> String
    private let choose: (Item) -> Void
    private let row: (Item, Bool) -> Row

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(items, id: key) { item in
                let picked = item[keyPath: key] == active
                row(item, picked)
                    .read(role: "option", name: label(item), states: picked ? ["selected"] : [])
                    .overlay {
                        PressTracker(passesClick: true) { phase, _ in
                            guard phase == .down else { return }
                            active = item[keyPath: key]
                            isFocused = true
                        }
                    }
            }
        }
        .read(role: "listbox", name: name, states: isFocused ? ["focused"] : [])
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .downArrow, .home, .end, .return]) { press in
            handle(press.key)
        }
    }

    // MARK: - Initializer
    public init(
        _ items: [Item],
        key: KeyPath<Item, Key>,
        active: Binding<Key?>,
        name: String = "",
        label: @escaping (Item) -> String,
        choose: @escaping (Item) -> Void = { _ in },
        @ViewBuilder row: @escaping (Item, Bool) -> Row
    ) {
        self.items = items
        self.key = key
        _active = active
        self.name = name
        self.label = label
        self.choose = choose
        self.row = row
    }

    // MARK: - Private
    private func handle(_ key: KeyEquivalent) -> KeyPress.Result {
        guard !items.isEmpty else { return .ignored }
        let keys = items.map { $0[keyPath: self.key] }
        let at = active.flatMap { keys.firstIndex(of: $0) }
        switch key {
        case .return:
            guard let at else { return .ignored }
            choose(items[at])

        case .upArrow:
            active = keys[max((at ?? keys.count) - 1, 0)]

        case .downArrow:
            active = keys[min((at ?? -1) + 1, keys.count - 1)]

        case .home:
            active = keys.first

        default:
            active = keys.last
        }
        return .handled
    }
}
