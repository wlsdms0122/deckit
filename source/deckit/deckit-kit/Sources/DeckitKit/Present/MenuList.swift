//
//  MenuList.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The rows of an open menu named `name`, each 28 points tall, as wide as its widest label. Where a row is checked, each
// row keeps room for the check before its label, and the checked one reads `checked`.
struct MenuList: View {
    // MARK: - Property
    let name: String
    let items: [MenuItem]
    let choose: (MenuItem) -> Void

    private var isMarked: Bool {
        items.contains { $0.isChecked }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                Button {
                    choose(item)
                } label: {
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
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .read(role: "menuitem", name: item.label, states: item.isChecked ? ["checked"] : [])
            }
        }
        .frame(minWidth: 120)
        .fixedSize()
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(.background)
                .shadow(radius: 4)
        )
        .read(role: "menu", name: name)
    }
}
