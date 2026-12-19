//
//  PlaygroundBasicsDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The basic parts live: buttons, icons, text, the spinner, notices, the empty state and the title bar.
struct PlaygroundBasicsDemo: View {
    // MARK: - Property
    private static let picture = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">\
        <rect width="64" height="64" rx="14" fill="#4f7cf7"/>\
        <rect x="14" y="14" width="16" height="16" rx="4" fill="#ffffff"/>\
        <rect x="34" y="34" width="16" height="16" rx="8" fill="#ffffff"/></svg>
        """

    let id: String
    @State private var presses = 0
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "button": button
            case "icon-button": iconButton
            case "icon": icon
            case "app-icon": appIcon
            case "text": text
            case "spinner": spinner
            case "notice": notice
            case "empty-state": emptyState
            case "title-bar": titleBar
            default: EmptyView()
            }
            if presses > 0 {
                Text("Pressed \(presses) times")
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var button: some View {
        PlaygroundBox("Plain, small and medium") {
            HStack {
                DeckitButton("Small", size: .small) { presses += 1 }
                DeckitButton("Medium") { presses += 1 }
            }
        }
        PlaygroundBox("Primary, small and medium") {
            HStack {
                DeckitButton("Small", size: .small, variant: .primary) { presses += 1 }
                DeckitButton("Medium", variant: .primary) { presses += 1 }
            }
        }
    }

    @ViewBuilder
    private var iconButton: some View {
        PlaygroundBox("Small and medium") {
            HStack {
                DeckitIconButton(symbol: "plus", title: "Add", size: .small) { presses += 1 }
                DeckitIconButton(symbol: "gear", title: "Settings") { presses += 1 }
            }
        }
        PlaygroundBox("Muted") {
            DeckitIconButton(symbol: "trash", title: "Delete", muted: true) { presses += 1 }
        }
    }

    @ViewBuilder
    private var icon: some View {
        PlaygroundBox("Sizes 12, 16, 20 and 24") {
            HStack(spacing: 12) {
                ForEach([12.0, 16, 20, 24], id: \.self) { size in
                    PlaygroundIcon(name: "star", size: size)
                }
            }
        }
        PlaygroundBox("Every name the kit draws") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .leading)], spacing: 8) {
                ForEach(DeckitIcon.symbols.keys.sorted(), id: \.self) { name in
                    HStack(spacing: 6) {
                        PlaygroundIcon(name: name)
                        Text(name)
                            .font(.system(size: 11))
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var appIcon: some View {
        PlaygroundBox("Small, row, lead and grid") {
            HStack(alignment: .bottom, spacing: 12) {
                DeckitAppIcon(Self.picture, size: .small, alt: "Small")
                DeckitAppIcon(Self.picture, size: .row, alt: "Row")
                DeckitAppIcon(Self.picture, size: .lead, alt: "Lead")
                DeckitAppIcon(Self.picture, size: .grid, alt: "Grid")
            }
        }
    }

    private var text: some View {
        PlaygroundBox("Body") {
            DeckitText("The quick brown fox jumps over the lazy dog.")
        }
    }

    private var spinner: some View {
        PlaygroundBox("Sizes 10, 14 and 24") {
            HStack(spacing: 16) {
                DeckitSpinner(size: 10)
                DeckitSpinner()
                DeckitSpinner(size: 24)
            }
        }
    }

    @ViewBuilder
    private var notice: some View {
        PlaygroundBox("Failure") {
            DeckitNotice("Could not save the file.")
        }
        PlaygroundBox("Warning") {
            DeckitNotice("The disk is almost full.", kind: .warning)
        }
        PlaygroundBox("With details and an action") {
            DeckitNotice(
                "Could not connect.",
                details: "The server did not answer in time.",
                action: PartAction("Try Again") { presses += 1 }
            )
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        PlaygroundBox("Empty") {
            DeckitEmptyState(title: "Nothing here", icon: { EmptyView() }, actions: { EmptyView() })
        }
        PlaygroundBox("With an icon, a hint and an action") {
            DeckitEmptyState(
                title: "No files",
                hint: "Add a file to begin.",
                icon: { PlaygroundIcon(name: "folder", size: 24) },
                actions: { DeckitButton("Add File") { presses += 1 } }
            )
        }
    }

    @ViewBuilder
    private var titleBar: some View {
        PlaygroundBox("Trailing") {
            DeckitTitleBar("Documents") {
                DeckitIconButton(symbol: "plus", title: "New") { presses += 1 }
            }
        }
        PlaygroundBox("Leading and trailing") {
            DeckitTitleBar(
                "Documents",
                leading: { DeckitIconButton(symbol: "chevronLeft", title: "Back") { presses += 1 } },
                trailing: { DeckitIconButton(symbol: "ellipsis", title: "More") { presses += 1 } }
            )
        }
    }
}
