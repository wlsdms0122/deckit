//
//  MenuButton.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// A button that opens a menu of `items` under it, drawn over the surface's content, read as a `menu` of `menuitem`s:
// a press on an item runs it and closes the menu, as a press outside it, a second press on the button or Escape does.
public struct MenuButton: View {
    // MARK: - Property
    private let title: String
    private let items: [MenuItem]
    @State private var id = UUID()
    @State private var isOpen = false

    public var body: some View {
        Button(title) { isOpen.toggle() }
            .read(role: "button", name: title, states: isOpen ? ["expanded"] : [])
            .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                guard isOpen else { return [] }
                return [
                    Presentation(
                        id: id,
                        anchor: anchor,
                        content: AnyView(MenuList(name: title, items: items) { item in
                            isOpen = false
                            item.run()
                        }),
                        close: { isOpen = false }
                    )
                ]
            }
    }

    // MARK: - Initializer
    public init(_ title: String, items: [MenuItem]) {
        self.title = title
        self.items = items
    }
}
