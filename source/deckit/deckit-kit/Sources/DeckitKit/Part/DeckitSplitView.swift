//
//  DeckitSplitView.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A sidebar beside the content, as `ui.splitView` lays one: `sidebar` in a card at the start, `width` wide but within
// `minimum` and `maximum` and leaving the content `contentMinimum`, and `content` in the rest. The toggle over the
// card's top folds the sidebar and unfolds it, as `isCollapsed` tells; the divider between them sizes it by its drag.
// The card reads as a `complementary` part named `name`, the divider a `separator` named `name`, the content `main`
// and the toggle a button `Hide <name>` or `Show <name>`, `expanded` or `not expanded`, as the page's split view reads.
public struct DeckitSplitView<Sidebar: View, Content: View>: View {
    // MARK: - Property
    public static var minimum: Double { 240 }
    public static var maximum: Double { 720 }
    public static var contentMinimum: Double { 360 }
    private static var between: Double { 8 }
    private static var bar: Double { 36 }

    @Environment(\.shellLook) private var look
    @Binding private var width: Double
    @Binding private var isCollapsed: Bool
    @State private var dragFrom: Double?
    private let name: String
    private let sidebar: Sidebar
    private let content: Content

    public var body: some View {
        GeometryReader { proxy in
            let total = proxy.size.width
            HStack(spacing: 0) {
                if !isCollapsed {
                    card(total)
                    divider(total)
                }
                content
                    .padding(.top, isCollapsed ? Self.bar : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .read(role: "main", name: "")
            }
            .overlay(alignment: .topLeading) { toggle }
        }
    }

    // MARK: - Initializer
    public init(
        width: Binding<Double>,
        isCollapsed: Binding<Bool>,
        name: String = "Sidebar",
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content
    ) {
        _width = width
        _isCollapsed = isCollapsed
        self.name = name
        self.sidebar = sidebar()
        self.content = content()
    }

    // MARK: - Public
    // The sidebar's width as `width` is drawn in a split view `total` wide: within its bounds, leaving the content its
    // room but never under the minimum.
    public static func drawn(_ width: Double, total: Double) -> Double {
        let room = max(minimum, total - contentMinimum - between)
        return min(max(width, minimum), maximum, room)
    }

    // MARK: - Private
    private var toggle: some View {
        let title = isCollapsed ? "Show \(name)" : "Hide \(name)"
        return Button {
            isCollapsed.toggle()
        } label: {
            Image(systemName: "sidebar.left")
                .font(.system(size: 13))
                .foregroundStyle(look.token.muted.color)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .padding(4)
        .read(role: "button", name: title, states: [isCollapsed ? "not expanded" : "expanded"])
    }

    private func card(_ total: Double) -> some View {
        sidebar
            .padding(.top, Self.bar)
            .frame(width: Self.drawn(width, total: total))
            .frame(maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: DeckitToken.controlRadius * 2)
                    .fill(look.token.hover.color)
            )
            .read(role: "complementary", name: name)
    }

    private func divider(_ total: Double) -> some View {
        Color.clear
            .frame(width: Self.between)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { drag in
                        let from = dragFrom ?? Self.drawn(width, total: total)
                        dragFrom = from
                        width = Self.drawn(from + drag.translation.width, total: total)
                    }
                    .onEnded { _ in dragFrom = nil }
            )
            .read(role: "separator", name: name)
    }
}
