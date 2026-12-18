//
//  DeckitFindBar.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

// A find bar, as `ui.findBar` with its count and steps makes one: a field for `text`, a toggle for `matchesCase`, the
// count of what is found (the `active` one shown of `matches`, `0/0` where nothing is, blank while nothing is typed),
// previous and next, and a button that puts it away. Return steps to the next, Shift-Return to the previous, Escape
// puts it away. The field reads as a `textbox` named by `placeholder` with its value, the count as text, and the rest
// as buttons, the toggle `pressed` or `not pressed`, as the page's find bar reads.
public struct DeckitFindBar: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var text: String
    @Binding private var matchesCase: Bool
    private let active: Int
    private let matches: Int
    private let placeholder: String
    private let next: () -> Void
    private let previous: () -> Void
    private let done: () -> Void

    public var body: some View {
        let count = Self.count(text: text, active: active, matches: matches)
        HStack(spacing: 4) {
            DeckitField(text: $text, placeholder: placeholder) {
                Image(systemName: "magnifyingglass")
            } submit: { _ in
                next()
            }
            .onKeyPress(keys: [.return, .escape]) { press in
                handle(press)
            }
            caseToggle
            Text(count)
                .font(DeckitToken.body.font)
                .monospacedDigit()
                .foregroundStyle(look.token.muted.color)
                .frame(minWidth: 36)
                .read(role: "text", name: count)
            DeckitIconButton(symbol: "chevron.up", title: "Previous (⇧↩)", size: .small, action: previous)
            DeckitIconButton(symbol: "chevron.down", title: "Next (↩)", size: .small, action: next)
            DeckitIconButton(symbol: "xmark", title: "Close", size: .small, action: done)
        }
    }

    // MARK: - Initializer
    public init(
        text: Binding<String>,
        matchesCase: Binding<Bool>,
        active: Int,
        matches: Int,
        placeholder: String = "Find in page",
        next: @escaping () -> Void,
        previous: @escaping () -> Void,
        done: @escaping () -> Void
    ) {
        _text = text
        _matchesCase = matchesCase
        self.active = active
        self.matches = matches
        self.placeholder = placeholder
        self.next = next
        self.previous = previous
        self.done = done
    }

    // MARK: - Public
    // The count shown while `text` is typed: the `active` one shown of `matches`, a dash before the first is shown.
    public static func count(text: String, active: Int, matches: Int) -> String {
        guard !text.isEmpty else { return "" }
        guard matches > 0 else { return "0/0" }
        return "\(active > 0 ? String(active) : "\u{2013}")/\(matches)"
    }

    // MARK: - Private
    private var caseToggle: some View {
        Button {
            matchesCase.toggle()
        } label: {
            Text("Aa")
                .font(DeckitToken.body.font)
                .foregroundStyle(matchesCase ? look.token.text.color : look.token.muted.color)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .fill(matchesCase ? look.token.selected.color : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Match case")
        .read(role: "button", name: "Match case", states: [matchesCase ? "pressed" : "not pressed"])
    }

    private func handle(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape {
            done()
        } else if press.modifiers.contains(.shift) {
            previous()
        } else {
            next()
        }
        return .handled
    }
}
