//
//  DeckitContents.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A split view with a table of contents, as the web's settings sidebar draws one: a `navigation` named `name` holding
// a `listbox` of an `option` for each section, beside a scroller of each section's view. An option pressed, or Up,
// Down, Home and End in the list, scrolls its section to the top at once: an animated scroll does not move in a
// window on no screen. An option takes its press as it goes down, in a key window or not, and gives the list the
// focus: a button in the focusable list loses its press to the focus in a key window. The section scrolled to the
// top, or the last one at the very bottom, marks its option `selected` and sets `current`.
public struct DeckitContents<Detail: View>: View {
    // MARK: - Property
    @Binding private var current: String
    @State private var tops: [String: CGFloat] = [:]
    @State private var end: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var gliding: String?
    @FocusState private var isFocused: Bool
    private let sections: [ContentsSection]
    private let name: String
    private let sidebarWidth: CGFloat
    private let detail: (ContentsSection) -> Detail

    private static var space: String { "deckit-contents" }
    // How far below the scroller's top a section may begin and still be the one scrolled to, as the web's.
    private static var reach: CGFloat { 48 }

    public var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                sidebar(proxy)
                    .frame(width: sidebarWidth)
                Divider()
                scroller
            }
        }
    }

    // MARK: - Initializer
    public init(
        sections: [ContentsSection],
        current: Binding<String>,
        name: String = "Sections",
        sidebarWidth: CGFloat = 180,
        @ViewBuilder detail: @escaping (ContentsSection) -> Detail
    ) {
        self.sections = sections
        _current = current
        self.name = name
        self.sidebarWidth = sidebarWidth
        self.detail = detail
    }

    // MARK: - Public
    // The index the list's `key` moves to from `index` among `count` items: Up and Down by one within the items,
    // Home and End to the first and the last; nil for any other key.
    static func moved(_ key: KeyEquivalent, from index: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        switch key {
        case .upArrow: return max(0, index - 1)
        case .downArrow: return min(count - 1, index + 1)
        case .home: return 0
        case .end: return count - 1
        default: return nil
        }
    }

    // MARK: - Private
    private var scroller: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(sections) { section in
                    detail(section)
                        .id(section.id)
                        .onGeometryChange(for: CGFloat.self) { geometry in
                            geometry.frame(in: .named(Self.space)).minY
                        } action: { top in
                            tops[section.id] = top
                            follow()
                        }
                }
                Color.clear
                    .frame(height: 0)
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        geometry.frame(in: .named(Self.space)).maxY
                    } action: { bottom in
                        end = bottom
                        follow()
                    }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .coordinateSpace(name: Self.space)
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.height
        } action: { now in
            height = now
            follow()
        }
    }

    private func sidebar(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(sections) { section in
                let isCurrent = section.id == current
                DeckitRow(section.title, active: isCurrent) {
                    Image(systemName: DeckitIcon.symbols[section.glyph] ?? "circle")
                        .frame(width: 16)
                }
                .contentShape(Rectangle())
                .read(role: "option", name: section.title, states: isCurrent ? ["selected"] : [])
                .overlay {
                    PressTracker { phase, _ in
                        guard phase == .down else { return }
                        isFocused = true
                        go(section, proxy)
                    }
                }
            }
        }
        .read(role: "listbox", name: "")
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 10)
        .padding(.horizontal, 8)
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .downArrow, .home, .end]) { press in
            let index = sections.firstIndex { $0.id == current } ?? 0
            guard let next = Self.moved(press.key, from: index, count: sections.count) else { return .ignored }
            go(sections[next], proxy)
            return .handled
        }
        .read(role: "navigation", name: name)
    }

    // Whether the scroller is at its very bottom, once both its height and its content's are known.
    private var atEnd: Bool {
        height > 0 && end > 0 && end <= height + 2
    }

    private func go(_ section: ContentsSection, _ proxy: ScrollViewProxy) {
        current = section.id
        if let top = tops[section.id], abs(top) < 1 { return }
        gliding = section.id
        proxy.scrollTo(section.id, anchor: .top)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1_500))
            guard gliding == section.id else { return }
            gliding = nil
            follow()
        }
    }

    private func follow() {
        if let gliding {
            guard atEnd || abs(tops[gliding] ?? 0) < 1 else { return }
            self.gliding = nil
        }
        guard let first = sections.first, let last = sections.last else { return }
        let next = atEnd ? last : sections.last { (tops[$0.id] ?? .infinity) <= Self.reach } ?? first
        if next.id != current { current = next.id }
    }
}
