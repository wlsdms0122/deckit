//
//  SelectWheelPage.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
@testable import DeckitKit

// A page that scrolls, taller than its surface, with a select's open list of `items` presented under a button near
// its top, as the select presents it. In `isContents`, the page is the detail of a split view with a table of
// contents, as Settings lays its sections.
struct SelectWheelPage: View {
    // MARK: - Property
    @State private var id = UUID()
    @State private var current = "fonts"
    let items: [MenuItem]
    var isContents = false

    // MARK: - Public
    var body: some View {
        if isContents {
            DeckitContents(
                sections: [
                    ContentsSection(id: "fonts", title: "Fonts", glyph: "textformat"),
                    ContentsSection(id: "more", title: "More", glyph: "ellipsis")
                ],
                current: $current
            ) { section in
                if section.id == "fonts" {
                    page
                } else {
                    Color.clear
                        .frame(height: 1200)
                }
            }
        } else {
            ScrollView(.vertical) {
                page
            }
        }
    }

    // MARK: - Private
    private var page: some View {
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
