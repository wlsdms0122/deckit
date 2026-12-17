//
//  StatusBarView.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The capsule: the scrolled region left of the fixed one, each item a button where the model lays it, read as the
// toolbar "Status Bar" with its buttons as they show, left to right.
struct StatusBarView: View {
    // MARK: - Property
    @ObservedObject var board: StatusBarBoard

    var body: some View {
        let layout = board.layout
        ZStack(alignment: .topLeading) {
            Capsule()
                .fill(Color.primary.opacity(0.08))
                .frame(width: layout.width, height: layout.height)
            if let scrolled = layout.scrolled {
                ZStack(alignment: .topLeading) {
                    ForEach(layout.shown(in: .scrolled), id: \.id) { laid in
                        button(laid).offset(x: laid.at.minX - layout.scroll)
                    }
                }
                .frame(width: scrolled.width, height: scrolled.height, alignment: .topLeading)
                .clipped()
                .offset(x: scrolled.minX, y: scrolled.minY)
            }
            if let fixed = layout.fixed {
                ForEach(layout.shown(in: .fixed), id: \.id) { laid in
                    button(laid).offset(x: fixed.minX + laid.at.minX, y: fixed.minY)
                }
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .read(role: "toolbar", name: "Status Bar")
    }

    // MARK: - Private
    @ViewBuilder
    private func button(_ laid: StatusBarLaidItem) -> some View {
        if let item = board.items[laid.id] {
            Button {
                board.onPress(item)
            } label: {
                face(item)
                    .frame(width: laid.at.width, height: laid.at.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(item.command == nil)
            .help(item.title)
            .read(role: "button", name: item.title, states: item.command == nil ? ["disabled"] : [])
            .deckitContextMenu { board.menu(laid.id) }
        }
    }

    private func face(_ item: StatusBarItem) -> some View {
        HStack(spacing: StatusBarModel.gap) {
            if let icon = item.icon, let symbol = StatusBarGlyph.symbols[icon] {
                Image(systemName: symbol)
                    .frame(width: StatusBarModel.glyph, height: StatusBarModel.glyph)
            }
            if !item.label.isEmpty {
                Text(item.label)
                    .lineLimit(1)
                    .fixedSize()
                    .read(role: "text", name: item.label)
            }
            if let count = item.count {
                Text(StatusBarModel.countText(count))
                    .lineLimit(1)
                    .fixedSize()
                    .read(role: "text", name: StatusBarModel.countText(count))
            }
        }
        .font(.system(size: StatusBarScreen.textSize))
        .foregroundStyle(item.tone == .attention ? Color.accentColor : Color.primary)
    }
}
