//
//  SelectWheelPage.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
@testable import DeckitKit

// A page that scrolls, taller than its surface, with a select's open list of `items` presented under a button near
// its top, as the select presents it.
struct SelectWheelPage: View {
    // MARK: - Property
    @State private var id = UUID()
    let items: [MenuItem]

    // MARK: - Public
    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Family 1")
                    .read(role: "combobox", name: "Font")
                    .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                        [
                            Presentation(
                                id: id,
                                anchor: anchor,
                                content: AnyView(
                                    MenuList(name: "Font", items: items, isListbox: true, maxRows: 10) { _ in }
                                ),
                                close: {}
                            )
                        ]
                    }
                    .padding(20)
                Color.clear
                    .frame(height: 1200)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
