//
//  DeckitQuickPick.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import SwiftUI

// A field over a list to pick from, as `ui.quickPick` makes one. The field keeps the focus: what is typed is `text`,
// the arrows move `active` over the options, a heading or a disabled one passed over, and Return picks it. `kind`
// tells a heading from an option, as `optionOf` does. A press on an option picks it. `commandKey` hears the Command
// key held down or let go while it is shown, and `height` the card's height with every row shown, `tallest` at most,
// past which the list scrolls. The field reads as an expanded `combobox` named by `placeholder` with its value, the
// list as a `listbox`, each option by `label` and `selected` while it is active, a disabled one `disabled`, and a
// heading as no line of its own, as the web quick pick reads. `scope` puts a chip before the field. `onKey` hears each
// key down first, but while text is composed, and takes it by answering true. With `onEnter`, Return tells it the
// active item, if any, and the text rather than picking. `onActive` hears the item made active, its index and whether
// the pointer made it, hovering it, or the arrows. Escape tells `onClose`. With `drags`, a press anywhere but on the
// list or the field's text drags the window it is in. `message` is said under the list, in the alert's ink where
// `isAlert`, as `set`'s `message` and `alert` say it on the web.
public struct DeckitQuickPick<Item, Key: Hashable, Row: View>: View {
    // MARK: - Property
    // The room around what is said under the list, as `.deckit-quick-pick-message` pads it.
    static var messagePadding: CGSize { CGSize(width: 12, height: 10) }

    @Environment(\.shellLook) private var look
    @Environment(\.surfaceModifiers) private var surfaceModifiers
    @Binding private var text: String
    @Binding private var active: Key?
    @FocusState private var isFocused: Bool
    @State private var watch = CommandKeyWatch()
    @State private var rowsHeight: Double = 0
    @State private var barHeight: Double = 0
    @State private var messageHeight: Double = 0
    private let items: [Item]
    private let key: KeyPath<Item, Key>
    private let placeholder: String
    private let message: String
    private let isAlert: Bool
    private let kind: (Item) -> QuickPickKind
    private let label: (Item) -> String
    private let pick: (Item) -> Void
    private let commandKey: (Bool) -> Void
    private let height: ((Double) -> Void)?
    private let tallest: Double
    private let row: (Item, Bool) -> Row
    private let scope: QuickPickScope?
    private let drags: Bool
    private let onKey: ((KeyPress) -> Bool)?
    private let onEnter: ((Item?, String) -> Void)?
    private let onActive: ((Item, Int, Bool) -> Void)?
    private let onClose: (() -> Void)?

    public var body: some View {
        let token = look.token
        VStack(spacing: 0) {
            bar(token)
                .onGeometryChange(for: Double.self) { $0.size.height } action: { barHeight = $0 }
            Rectangle()
                .fill(token.hover.color)
                .frame(height: 1)
            ScrollView {
                rows
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .frame(maxHeight: max(tallest - barHeight - 1 - messageHeight, 0))
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                if !message.isEmpty {
                    said(token)
                }
            }
            .onGeometryChange(for: Double.self) { $0.size.height } action: { messageHeight = $0 }
        }
        .onAppear {
            isFocused = true
            watch.start(surfaceModifiers, commandKey)
        }
        .onDisappear { watch.stop(commandKey) }
        .onChange(of: isFocused) { _, focused in
            if !focused { watch.stop(commandKey) }
        }
        .onChange(of: barHeight + 1 + rowsHeight + messageHeight, initial: true) { _, whole in
            height?(min(tallest, whole.rounded(.up)))
        }
    }

    // MARK: - Initializer
    public init(
        _ items: [Item],
        key: KeyPath<Item, Key>,
        text: Binding<String>,
        active: Binding<Key?>,
        placeholder: String = "",
        message: String = "",
        isAlert: Bool = false,
        kind: @escaping (Item) -> QuickPickKind = { _ in .option },
        label: @escaping (Item) -> String,
        pick: @escaping (Item) -> Void,
        commandKey: @escaping (Bool) -> Void = { _ in },
        height: ((Double) -> Void)? = nil,
        tallest: Double = .infinity,
        scope: QuickPickScope? = nil,
        drags: Bool = false,
        onKey: ((KeyPress) -> Bool)? = nil,
        onEnter: ((Item?, String) -> Void)? = nil,
        onActive: ((Item, Int, Bool) -> Void)? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder row: @escaping (Item, Bool) -> Row
    ) {
        self.items = items
        self.key = key
        _text = text
        _active = active
        self.placeholder = placeholder
        self.message = message
        self.isAlert = isAlert
        self.kind = kind
        self.label = label
        self.pick = pick
        self.commandKey = commandKey
        self.height = height
        self.tallest = tallest
        self.row = row
        self.scope = scope
        self.drags = drags
        self.onKey = onKey
        self.onEnter = onEnter
        self.onActive = onActive
        self.onClose = onClose
    }

    // MARK: - Public
    // The option `by` steps from `from` among `kinds`, a heading or a disabled one passed over and a step past either
    // end staying; the first or last option where none is active.
    public static func stepped(from: Int?, by: Int, kinds: [QuickPickKind]) -> Int? {
        let options = kinds.indices.filter { kinds[$0] == .option }
        guard let from, let at = options.firstIndex(of: from) else { return by < 0 ? options.last : options.first }
        let to = at + by
        return options[options.indices.contains(to) ? to : at]
    }

    // MARK: - Private
    private func bar(_ token: TokenLook) -> some View {
        HStack(spacing: 8) {
            if let scope {
                chip(scope, token)
            }
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(DeckitToken.body.font)
                .foregroundStyle(token.text.color)
                .focused($isFocused)
                // One handler for `onKey` and the arrows, so `onKey` hears an arrow before the list steps on it.
                .onKeyPress(phases: [.down, .repeat]) { press in
                    if press.phase == .down, let onKey, !Self.isComposing, onKey(press) {
                        return .handled
                    }
                    guard press.key == .upArrow || press.key == .downArrow else { return .ignored }
                    return step(press.key == .upArrow ? -1 : 1)
                }
                // Return as a key press, whose action is the one drawn last, over the items listed now.
                .onKeyPress(keys: [.return, Self.keypadEnter]) { _ in
                    guard !Self.isComposing else { return .ignored }
                    enter()
                    return .handled
                }
                .onKeyPress(.escape) {
                    guard let onClose else { return .ignored }
                    onClose()
                    return .handled
                }
                .read(role: "combobox", name: placeholder, states: ["expanded"], value: text)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .dragsWindow(drags)
    }

    private func chip(_ scope: QuickPickScope, _ token: TokenLook) -> some View {
        HStack(spacing: 4) {
            if let icon = scope.icon, scope.isAppIcon {
                DeckitAppIcon(icon, size: .small)
            } else if let icon = scope.icon {
                Image(systemName: DeckitIcon.symbols[icon] ?? icon)
                    .font(.system(size: 12))
                    .foregroundStyle(token.muted.color)
                    .frame(width: AppIconSize.small.points, height: AppIconSize.small.points)
            }
            Text(scope.label)
                .font(DeckitToken.body.font)
                .foregroundStyle(token.text.color)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(token.hover.color, in: RoundedRectangle(cornerRadius: DeckitToken.controlRadius))
    }

    private func said(_ token: TokenLook) -> some View {
        Text(message)
            .foregroundStyle((isAlert ? token.alertInk : token.muted).color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Self.messagePadding.height)
            .padding(.horizontal, Self.messagePadding.width)
            .read(role: isAlert ? "alert" : "text", name: message)
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(items, id: key) { item in
                switch kind(item) {
                case .heading:
                    row(item, false)

                case .option, .disabled:
                    option(item)
                }
            }
        }
        .padding(DeckitToken.floatMargin / 2)
        .read(role: "listbox", name: placeholder)
    }

    private func option(_ item: Item) -> some View {
        let picked = item[keyPath: key] == active
        let disabled = kind(item) == .disabled
        let states = (picked ? ["selected"] : []) + (disabled ? ["disabled"] : [])
        return row(item, picked)
            .read(role: "option", name: label(item), states: states)
            .onHover { inside in
                guard inside, !disabled, !picked else { return }
                made(item, pointer: true)
            }
            .overlay {
                PressTracker(passesClick: true) { phase, _ in
                    guard phase == .down, !disabled else { return }
                    active = item[keyPath: key]
                    pick(item)
                }
            }
    }

    private func step(_ by: Int) -> KeyPress.Result {
        let keys = items.map { $0[keyPath: key] }
        let from = active.flatMap { keys.firstIndex(of: $0) }
        guard let to = Self.stepped(from: from, by: by, kinds: items.map(kind)) else { return .ignored }
        made(items[to], pointer: false)
        return .handled
    }

    // `item` made the active one, by the pointer or the arrows, told to `onActive`.
    private func made(_ item: Item, pointer: Bool) {
        active = item[keyPath: key]
        guard let index = items.firstIndex(where: { $0[keyPath: key] == item[keyPath: key] }) else { return }
        onActive?(item, index, pointer)
    }

    // Return: the active option and the text told to `onEnter` where there is one, else the active option picked.
    private func enter() {
        let item = items.first { $0[keyPath: key] == active && kind($0) == .option }
        if let onEnter { return onEnter(item, text) }
        guard let item else { return }
        pick(item)
    }

    // The key pad's Enter, which picks as Return does.
    private static var keypadEnter: KeyEquivalent {
        KeyEquivalent("\u{3}")
    }

    // Whether text is being composed in a field of the app's, which its keys go to.
    private static var isComposing: Bool {
        NSApp.windows.contains { ($0.firstResponder as? NSTextView)?.hasMarkedText() == true }
    }
}
