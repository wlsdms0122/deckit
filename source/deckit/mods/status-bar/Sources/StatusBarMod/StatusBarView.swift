//
//  StatusBarView.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The capsule: the scrolled region left of the fixed one, which a turn of the wheel over it scrolls, each item a
// button where the model lays it, read as the toolbar "Status Bar" with its buttons as they show, the scrolled
// region's left to right and then the fixed one's. An item is one view in either region, so it keeps its ref as it is
// kept or no longer kept.
struct StatusBarView: View {
    // MARK: - Property
    // How far from an end of the scrolled region what goes on past that end fades.
    private static let fade: CGFloat = 12
    @ObservedObject var board: StatusBarBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        let layout = board.layout
        ZStack(alignment: .topLeading) {
            Capsule()
                .fill(Color.primary.opacity(0.08))
                .frame(width: layout.width, height: layout.height)
            if let scrolled = layout.scrolled {
                Color.clear
                    .frame(width: scrolled.width, height: scrolled.height)
                    .wheel { delta in board.onTurn(StatusBarModel.turn(dx: delta.dx, dy: delta.dy)) }
                    .offset(x: scrolled.minX, y: scrolled.minY)
            }
            ForEach(layout.shown(in: .scrolled) + layout.shown(in: .fixed), id: \.id) { laid in
                let drawn = Self.drawn(laid, in: layout)
                button(laid, opening: Self.opening(laid, drawn: drawn, in: layout))
                    .mask(alignment: .topLeading) {
                        Self.mask(laid, drawn: drawn, in: layout)
                    }
                    .allowsHitTesting(!drawn.shown.isEmpty)
                    .offset(x: drawn.at.minX, y: drawn.at.minY)
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .read(role: "toolbar", name: "Status Bar")
    }

    // MARK: - Private
    // Where an item is drawn in the capsule, and the part of it its region shows: a scrolled item shifted by the scroll
    // and cut to the scrolled region, a fixed one whole.
    private static func drawn(_ laid: StatusBarLaidItem, in layout: StatusBarLayout) -> StatusBarDrawnItem {
        guard laid.region == .scrolled, let scrolled = layout.scrolled else {
            let fixed = layout.fixed ?? .zero
            let at = CGRect(
                x: fixed.minX + laid.at.minX,
                y: fixed.minY,
                width: laid.at.width,
                height: laid.at.height
            )
            return StatusBarDrawnItem(at: at, shown: at)
        }
        let at = CGRect(
            x: scrolled.minX + laid.at.minX - layout.scroll,
            y: scrolled.minY,
            width: laid.at.width,
            height: laid.at.height
        )
        let shown = at.intersection(scrolled)
        return StatusBarDrawnItem(at: at, shown: shown.isNull ? CGRect(origin: at.origin, size: .zero) : shown)
    }

    // What of an item shows, in it: a fixed one whole, a scrolled one where the scrolled region lies, fading out at an
    // end of the region past which more goes on.
    @ViewBuilder
    private static func mask(
        _ laid: StatusBarLaidItem,
        drawn: StatusBarDrawnItem,
        in layout: StatusBarLayout
    ) -> some View {
        if laid.region == .scrolled, let scrolled = layout.scrolled, scrolled.width > 0 {
            let edge = min(fade / scrolled.width, 0.5)
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(layout.scroll > 0 ? 0 : 1), location: 0),
                    .init(color: .black, location: edge),
                    .init(color: .black, location: 1 - edge),
                    .init(color: .black.opacity(layout.scroll < layout.most ? 0 : 1), location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: scrolled.width, height: scrolled.height)
            .offset(x: scrolled.minX - drawn.at.minX, y: scrolled.minY - drawn.at.minY)
        } else {
            Rectangle()
                .frame(width: drawn.shown.width, height: drawn.shown.height)
                .offset(x: drawn.shown.minX - drawn.at.minX, y: drawn.shown.minY - drawn.at.minY)
        }
    }

    // Where the menu of an item opens in it: under the capsule at the left end of what shows of it, as the model has
    // it, or nil for an item scrolled out.
    private static func opening(
        _ laid: StatusBarLaidItem,
        drawn: StatusBarDrawnItem,
        in layout: StatusBarLayout
    ) -> CGPoint? {
        guard let rect = laid.rect,
              let menu = StatusBarModel.menu(layout, fixed: [], at: CGPoint(x: rect.midX, y: rect.midY))
        else { return nil }
        return CGPoint(x: menu.point.x - drawn.at.minX, y: menu.point.y - drawn.at.minY)
    }

    @ViewBuilder
    private func button(_ laid: StatusBarLaidItem, opening: CGPoint?) -> some View {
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
            .deckitContextMenu(at: opening) { board.menu(laid.id) }
        }
    }

    private func face(_ item: StatusBarItem) -> some View {
        HStack(spacing: StatusBarModel.gap) {
            if let icon = item.icon, let symbol = DeckitIcon.symbols[icon] {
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
        .font(Font(look.textFont(size: StatusBarScreen.textSize)))
        .foregroundStyle(item.tone == .attention ? Color.accentColor : Color.primary)
    }
}
