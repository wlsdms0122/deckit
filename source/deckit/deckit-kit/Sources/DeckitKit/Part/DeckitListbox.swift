//
//  DeckitListbox.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The kit's listbox, as `ui.listbox` makes one: a row of `row` for each item, one of them picked, the item whose key is
// `active`, laid in `columns` columns `spacing` apart. A press on a row, a seat's too, picks it, chooses it unless
// `choosesOnPress` is false, where the row runs its own press as it is let go, and takes the focus but where `focuses`
// is false, the field it lists for keeping the keys, as the page's listbox chooses on the press;
// while it holds the focus, the arrows step the pick, left and right by one and up and down by a row where there is
// more than one column, a step past either end staying, Home and End take the first and last, and Return chooses the
// one picked. It reads as a `listbox` named `name`, never focused, as the page's listbox takes no focus,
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
    private let choosesOnPress: Bool
    private let focuses: Bool
    private let row: (Item, Bool) -> Row
    private let columns: Int
    private let spacing: Double

    public var body: some View {
        laid
            .read(role: "listbox", name: name)
            .focusable(focuses)
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: [.upArrow, .downArrow, .leftArrow, .rightArrow, .home, .end, .return]) { press in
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
        choosesOnPress: Bool = true,
        focuses: Bool = true,
        columns: Int = 1,
        spacing: Double = 0,
        @ViewBuilder row: @escaping (Item, Bool) -> Row
    ) {
        self.items = items
        self.key = key
        _active = active
        self.name = name
        self.label = label
        self.choose = choose
        self.choosesOnPress = choosesOnPress
        self.focuses = focuses
        self.row = row
        self.columns = max(columns, 1)
        self.spacing = spacing
    }

    // MARK: - Private
    @ViewBuilder
    private var laid: some View {
        if columns == 1 {
            VStack(spacing: spacing) { rows }
        } else {
            let column = GridItem(.flexible(), spacing: spacing, alignment: .top)
            LazyVGrid(columns: Array(repeating: column, count: columns), alignment: .leading, spacing: spacing) {
                rows
            }
        }
    }

    private var rows: some View {
        ForEach(items, id: key) { item in
            let picked = item[keyPath: key] == active
            row(item, picked)
                .read(role: "option", name: label(item), states: picked ? ["selected"] : [])
                .overlay {
                    PressTracker(passesClick: true) { phase, _ in
                        guard phase == .down else { return }
                        active = item[keyPath: key]
                        if focuses { isFocused = true }
                        if choosesOnPress { choose(item) }
                    }
                }
        }
    }

    // How far an arrow steps the pick, or nil for one that does not step it.
    private func step(_ key: KeyEquivalent) -> Int? {
        switch key {
        case .upArrow:
            return -columns

        case .downArrow:
            return columns

        case .leftArrow where columns > 1:
            return -1

        case .rightArrow where columns > 1:
            return 1

        default:
            return nil
        }
    }

    private func handle(_ key: KeyEquivalent) -> KeyPress.Result {
        guard !items.isEmpty else { return .ignored }
        let keys = items.map { $0[keyPath: self.key] }
        let at = active.flatMap { keys.firstIndex(of: $0) }
        switch key {
        case .return:
            guard let at else { return .ignored }
            choose(items[at])

        case .upArrow, .downArrow, .leftArrow, .rightArrow:
            guard let step = step(key) else { return .ignored }
            guard let at else {
                active = step < 0 ? keys.last : keys.first
                return .handled
            }
            let to = at + step
            active = keys[keys.indices.contains(to) ? to : at]

        case .home:
            active = keys.first

        default:
            active = keys.last
        }
        return .handled
    }
}
