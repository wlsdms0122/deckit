//
//  PlaygroundView.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The window: the search and the parts it finds by group on the left, the part picked on the right.
struct PlaygroundView: View {
    // MARK: - Property
    @Bindable var board: PlaygroundBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(spacing: 0) {
            DeckitTitleBar("UI Playground") {
                EmptyView()
            }
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 220)
                Divider()
                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 720, minHeight: 480)
    }

    // MARK: - Private
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            DeckitField(
                text: $board.query,
                label: "Search parts",
                placeholder: "Search",
                clearable: true,
                glyph: { PlaygroundIcon(name: "search") },
                submit: { _ in board.pickFirst() }
            )
            .padding(.horizontal, 10)
            .padding(.top, 8)
            ScrollView(.vertical) {
                list
                    .padding(.horizontal, 6)
                    .padding(.bottom, 12)
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        let shelves = board.shelves
        if shelves.isEmpty {
            DeckitEmptyState(
                title: "No part found",
                hint: "Try another word.",
                icon: { PlaygroundIcon(name: "search") },
                actions: { EmptyView() }
            )
        } else {
            // Read by a seat as the listbox "Parts": a group named for each shelf, each part an option named for it.
            VStack(alignment: .leading, spacing: 2) {
                ForEach(shelves) { shelf in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(shelf.group.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(look.token.muted.color)
                            .padding(.horizontal, 8)
                            .padding(.top, 10)
                        ForEach(shelf.parts) { part in
                            DeckitRow(part.name, size: .small, active: board.picked == part.id)
                                .read(role: "option", name: part.name)
                                .press { board.picked = part.id }
                        }
                    }
                    .read(role: "group", name: shelf.group.title)
                }
            }
            .read(role: "listbox", name: "Parts")
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let part = board.part {
            ScrollView(.vertical) {
                PlaygroundDetail(part: part, keys: board.keys, files: board.files, page: board.page)
                    .id(part.id)
                    .padding(20)
            }
        } else {
            DeckitEmptyState(
                title: "No part picked",
                hint: "Pick a part on the left.",
                icon: { EmptyView() },
                actions: { EmptyView() }
            )
        }
    }
}
