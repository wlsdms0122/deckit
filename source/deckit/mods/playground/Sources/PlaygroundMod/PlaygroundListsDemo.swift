//
//  PlaygroundListsDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The list parts live: rows, a list and a listbox.
struct PlaygroundListsDemo: View {
    // MARK: - Property
    private static let fruits = PlaygroundFruit.all.filter { $0.kind != .heading }

    let id: String
    @State private var active: String? = "apple"
    @State private var gridActive: String? = "apple"
    @State private var told = ""
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "row": row
            case "list": list
            case "listbox": listbox
            default: EmptyView()
            }
            if !told.isEmpty {
                Text(told)
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var row: some View {
        PlaygroundBox("Medium and small") {
            DeckitRow("Medium row")
            DeckitRow("Small row", size: .small)
        }
        PlaygroundBox("With a glyph") {
            DeckitRow("Documents") { PlaygroundIcon(name: "folder") }
        }
        PlaygroundBox("Active") {
            DeckitRow("Active row", active: true)
        }
        PlaygroundBox("A label of its own, pressed") {
            DeckitRow(glyph: { PlaygroundIcon(name: "star") }, label: {
                HStack {
                    Text("Starred")
                    Spacer()
                    Text("3")
                        .foregroundStyle(look.token.muted.color)
                }
            })
            .press { told = "Pressed Starred" }
        }
    }

    @ViewBuilder
    private var list: some View {
        PlaygroundBox("Keyed rows") {
            DeckitList(Array(Self.fruits.prefix(3)), key: \.id, name: "Fruits") { fruit in
                DeckitRow(fruit.name)
            }
        }
        PlaygroundBox("At most four rows, scrolling") {
            DeckitList(Self.fruits, key: \.id, maxRows: 4, size: .small, name: "Fruits") { fruit in
                DeckitRow(fruit.name, size: .small)
            }
        }
    }

    @ViewBuilder
    private var listbox: some View {
        PlaygroundBox("One column; the arrows step the pick, Return chooses") {
            DeckitListbox(
                Self.fruits,
                key: \.id,
                active: $active,
                name: "Fruits",
                label: \.name,
                choose: { told = "Chose \($0.name)" }
            ) { fruit, picked in
                DeckitRow(fruit.name, active: picked)
            }
        }
        PlaygroundBox("Three columns") {
            DeckitListbox(
                Self.fruits,
                key: \.id,
                active: $gridActive,
                name: "Fruit grid",
                label: \.name,
                choose: { told = "Chose \($0.name)" },
                columns: 3,
                spacing: 4
            ) { fruit, picked in
                DeckitRow(fruit.name, size: .small, active: picked)
            }
        }
    }
}
