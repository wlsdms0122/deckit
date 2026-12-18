//
//  PlaygroundBrowserDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The parts the Browser lays, live: a split view with its tabs in a tree and an address field with its candidates.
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
    private static let sites = ["deckit.dev", "deckit.dev/mods", "deckit.dev/kit", "news.example", "mail.example"]

    let id: String
    @State private var selection: String? = "news"
    @State private var expanded: Set<String> = ["reading"]
    @State private var width = DeckitSplitView<EmptyView, EmptyView>.minimum
    @State private var isCollapsed = false
    @State private var address = ""
    @State private var told = ""
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "split-view": splitView
            case "tree": tree
            case "combobox": combobox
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
