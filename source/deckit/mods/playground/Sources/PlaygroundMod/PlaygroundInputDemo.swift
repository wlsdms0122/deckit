//
//  PlaygroundInputDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The input parts live: the field, the inline edit and the menus.
struct PlaygroundInputDemo: View {
    // MARK: - Property
    private static let sizes = ["Small", "Medium", "Large"]

    let id: String
    @State private var text = ""
    @State private var found = "Hello"
    @State private var told = ""
    @State private var name = "Notes.txt"
    @State private var isEditing = false
    @State private var size = "Medium"
    @State private var isMenuOpen = false
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "field": field
            case "inline-edit": inlineEdit
            case "menu-button": menuButton
            case "menu": menu
            case "context-menu": contextMenu
            default: EmptyView()
            }
            if !told.isEmpty {
                Text(told)
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    // MARK: - Private
    private var items: [MenuItem] {
        Self.sizes.map { choice in
            MenuItem(choice, isChecked: size == choice) {
                size = choice
                told = "Picked \(choice)"
            }
        }
    }

    @ViewBuilder
    private var field: some View {
        PlaygroundBox("Text") {
            DeckitField(
                text: $text,
                placeholder: "Type and press Return",
                glyph: { EmptyView() },
                submit: { told = "Return with \"\($0)\"" }
            )
        }
        PlaygroundBox("With a glyph, clearable") {
            DeckitField(
                text: $found,
                label: "Find",
                placeholder: "Find",
                clearable: true,
                glyph: { PlaygroundIcon(name: "search") }
            )
        }
    }

    private var inlineEdit: some View {
        PlaygroundBox("Rename; a name with a slash is refused") {
            HStack {
                DeckitInlineEdit(name, isEditing: $isEditing, name: "Name", selectStem: true) { typed in
                    guard !typed.contains("/") else { return "A name holds no slash." }
                    name = typed
                    return nil
                }
                DeckitButton("Rename", size: .small) { isEditing = true }
            }
        }
    }

    private var menuButton: some View {
        PlaygroundBox("Items, one checked") {
            MenuButton("Size: \(size)", items: items)
        }
    }

    private var menu: some View {
        PlaygroundBox("Opened by the owner, below") {
            DeckitButton("Open Menu") { isMenuOpen = true }
                .deckitMenu(isPresented: $isMenuOpen, items: items)
        }
    }

    @ViewBuilder
    private var contextMenu: some View {
        PlaygroundBox("At the pointer") {
            area("Secondary click here")
                .deckitContextMenu { items }
        }
        PlaygroundBox("At a point") {
            area("Secondary click here; the menu opens at the top left")
                .deckitContextMenu(at: CGPoint(x: 8, y: 8)) { items }
        }
    }

    private func area(_ words: String) -> some View {
        Text(words)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                    .fill(look.token.hover.color)
            )
    }
}
