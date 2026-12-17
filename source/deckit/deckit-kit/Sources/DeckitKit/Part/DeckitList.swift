//
//  DeckitList.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The kit's keyed list, as `ui.list` draws one: a row of `row` for each item, the item of the same `key` keeping its
// view. With `maxRows`, as tall as that many rows of `size`, scrolling past them. `role` is what it is to whoever
// reads it, `list`, `listbox` where its rows are chosen, or `presentation` where what holds it is what its rows are
// items of, and then it is no part of its own; `name` is what it is called.
public struct DeckitList<Item, Key: Hashable, Row: View>: View {
    // MARK: - Property
    private static var unread: Set<String> { ["presentation", "none"] }

    private let items: [Item]
    private let key: KeyPath<Item, Key>
    private let maxRows: Int
    private let size: RowSize
    private let role: String
    private let name: String
    private let row: (Item) -> Row

    public var body: some View {
        let rows = VStack(spacing: 0) {
            ForEach(items, id: key) { item in row(item) }
        }
        let shown = Group {
            if maxRows > 0 {
                ScrollView(.vertical) { rows }
                    .frame(maxHeight: Double(maxRows) * size.height)
            } else {
                rows
            }
        }
        if Self.unread.contains(role) {
            shown
        } else {
            shown.read(role: role, name: name)
        }
    }

    // MARK: - Initializer
    public init(
        _ items: [Item],
        key: KeyPath<Item, Key>,
        maxRows: Int = 0,
        size: RowSize = .medium,
        role: String = "list",
        name: String = "",
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.items = items
        self.key = key
        self.maxRows = maxRows
        self.size = size
        self.role = role
        self.name = name
        self.row = row
    }
}
