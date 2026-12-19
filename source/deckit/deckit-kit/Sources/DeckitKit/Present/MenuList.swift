//
//  MenuList.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The rows of an open menu named `name`, each 28 points tall, as wide as its widest label. Where a row is checked, each
// row keeps room for the check before its label, and the checked one reads `checked`. A row is chosen as the primary
// button goes down on it, a seat's press and a first press into a window that is not key among them. As a select's
// popup (`isListbox`) it is read as `ui.select`'s is, a `listbox` of `option`s with the checked one `selected`. With
// `maxRows`, as tall as that many rows, scrolling past them; a seat reads the rows it shows.
struct MenuList: View {
    // MARK: - Property
    static let rowHeight: CGFloat = 28

    let name: String
    let items: [MenuItem]
    var isListbox = false
    var maxRows = 0
    let choose: (MenuItem) -> Void

    private var isMarked: Bool {
        items.contains { $0.isChecked }
    }

    var body: some View {
        Group {
            if maxRows > 0, items.count > maxRows {
                ScrollView(.vertical) {
                    rows
                }
                .fixedSize(horizontal: true, vertical: false)
                .frame(height: Double(maxRows) * Self.rowHeight)
                .modifier(ReadClipModifier())
            } else {
                rows
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(.background)
                .shadow(radius: 4)
        )
        .read(role: isListbox ? "listbox" : "menu", name: name)
    }

    // MARK: - Private
    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                HStack(spacing: 4) {
                    if isMarked {
                        Image(systemName: "checkmark")
                            .opacity(item.isChecked ? 1 : 0)
                            .frame(width: 12)
                    }
                    Text(item.label)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                .overlay(
                    PressTracker { phase, _ in
                        guard phase == .down else { return }
                        choose(item)
                    }
                )
                .read(
                    role: isListbox ? "option" : "menuitem",
                    name: item.label,
                    states: item.isChecked ? [isListbox ? "selected" : "checked"] : []
                )
            }
        }
        .frame(minWidth: 120)
        .fixedSize()
    }
}
