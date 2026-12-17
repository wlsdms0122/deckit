//
//  MenuList.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// The rows of an open menu named `name`, each 28 points tall, as wide as its widest label. Where a row is checked, each
// row keeps room for the check before its label, and the checked one reads `checked`. A row is chosen as the primary
// button goes down on it, a seat's press and a first press into a window that is not key among them.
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
                .overlay(
                    PressTracker { phase, _ in
                        guard phase == .down else { return }
                        choose(item)
                    }
                )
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
