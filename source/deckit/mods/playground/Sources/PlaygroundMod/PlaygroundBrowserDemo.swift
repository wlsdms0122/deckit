//
//  PlaygroundBrowserDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The parts the Browser lays, live: a split view with its tabs in a tree, an address field with its
// candidates, a find bar, a popover and a colour picker.
struct PlaygroundBrowserDemo: View {
    // MARK: - Property
    private static let tabs = [
        TreeNode(
            "reading",
            label: "Reading",
            symbol: "folder",
            children: [
                TreeNode("news", label: "News", symbol: "globe"),
                TreeNode("weather", label: "Weather", symbol: "globe")
            ]
        ),
        TreeNode("mail", label: "Mail", symbol: "globe"),
        TreeNode("notes", label: "Notes", symbol: "globe")
    ]
    private static let words = "the kit lays a page; the kit finds in it, and the kit counts what it found".split(
        separator: " "
    )
    private static let sites = ["deckit.dev", "deckit.dev/mods", "deckit.dev/kit", "news.example", "mail.example"]

    let id: String
    @State private var selection: String? = "news"
    @State private var expanded: Set<String> = ["reading"]
    @State private var width = DeckitSplitView<EmptyView, EmptyView>.minimum
    @State private var isCollapsed = false
    @State private var address = ""
    @State private var sought = ""
    @State private var matchesCase = false
    @State private var shown = 0
    @State private var isPopoverOpen = false
    @State private var told = ""
    @State private var colour = PickedColour(hex: "#4b8bf4") ?? PickedColour(hue: 0, saturation: 0, value: 0)
    @State private var isColourModalOpen = false
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "split-view": splitView
            case "tree": tree
            case "combobox": combobox
            case "find-bar": findBar
            case "popover": popover
            case "color-picker": colorPicker
            default: EmptyView()
            }
            if !told.isEmpty {
                Text(told)
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    // MARK: - Private
    private var splitView: some View {
        PlaygroundBox("A sidebar of tabs beside a page") {
            DeckitSplitView(width: $width, isCollapsed: $isCollapsed, name: "Tabs") {
                tabTree
                    .padding(.horizontal, 8)
            } content: {
                Text(selection.map { "The page of \($0)" } ?? "No tab")
                    .foregroundStyle(look.token.muted.color)
                    .padding(12)
            }
            .frame(height: 240)
        }
    }

    private var tree: some View {
        PlaygroundBox("Tabs and their groups, the arrows stepping and folding") {
            tabTree
                .frame(maxWidth: 260, alignment: .leading)
        }
    }

    private var combobox: some View {
        PlaygroundBox("Type de to see the sites it finds") {
            DeckitCombobox(
                text: $address,
                candidates: Self.sites.filter { !address.isEmpty && $0.hasPrefix(address.lowercased()) },
                key: \.self,
                label: "Address",
                placeholder: "Search or enter an address",
                labelOf: { $0 },
                choose: { site in
                    address = site
                    told = "Opened \(site)"
                },
                submit: { told = "Opened \($0)" }
            ) { site, picked in
                DeckitRow(site, size: .small, active: picked) {
                    Image(systemName: "globe")
                }
            }
            .frame(maxWidth: 320)
        }
    }

    private var findBar: some View {
        let matches = Self.words.filter { !sought.isEmpty && $0.hasPrefix(sought) }.count
        return PlaygroundBox("Type kit to count it in the line under the bar") {
            DeckitFindBar(
                text: $sought,
                matchesCase: $matchesCase,
                active: min(shown, matches),
                matches: matches,
                next: { shown = matches == 0 ? 0 : shown % matches + 1 },
                previous: { shown = matches == 0 ? 0 : shown <= 1 ? matches : shown - 1 },
                done: {
                    sought = ""
                    told = "Put the find bar away"
                }
            )
            .frame(maxWidth: 420)
            Text(Self.words.joined(separator: " "))
                .foregroundStyle(look.token.muted.color)
        }
    }

    private var popover: some View {
        PlaygroundBox("A card of downloads under its button") {
            DeckitButton("Downloads") { isPopoverOpen.toggle() }
                .deckitPopover(isPresented: $isPopoverOpen, name: "Downloads") {
                    VStack(alignment: .leading, spacing: 6) {
                        DeckitText("Downloads")
                        Text("Nothing downloaded yet")
                            .foregroundStyle(look.token.muted.color)
                    }
                    .frame(width: 220, alignment: .leading)
                }
        }
    }

    @ViewBuilder
    private var colorPicker: some View {
        PlaygroundBox("Drag in the area or the strip, or type a hex") {
            DeckitColorPicker(colour: $colour)
                .frame(maxWidth: 280)
            Text("Picked \(colour.hex)")
                .foregroundStyle(look.token.muted.color)
        }
        PlaygroundBox("A modal to pick one, its Use colour button keeping it") {
            DeckitButton("Pick a Colour") { isColourModalOpen = true }
            if isColourModalOpen {
                DeckitColorModal(
                    colour: colour,
                    pick: { picked in
                        colour = picked
                        isColourModalOpen = false
                    },
                    cancel: { isColourModalOpen = false }
                )
                .frame(width: 320, height: 400)
            }
        }
    }

    private var tabTree: some View {
        DeckitTree(
            Self.tabs,
            selection: $selection,
            expanded: $expanded,
            name: "Tabs",
            choose: { told = "Chose \($0.label)" }
        ) { node, picked in
            DeckitRow(node.label, size: .small, active: picked) {
                Image(systemName: node.symbol)
            }
        }
    }
}
