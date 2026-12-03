//
//  Dialog.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A dialog a page asked, as deckit hands it, and where it stands in its window: `rect` in the window's coordinates,
// from its frame's top left, and `whole` whether it covers the window's content.
public struct Dialog<Ask: Hashable, Window: Hashable>: Equatable {
    public enum Kind: String, Sendable {
        case alert
        case confirm
        case prompt
        case leave
    }

    // What a dialog answers its page: a prompt's text, true or false, or null.
    public enum Answer: Equatable, Sendable {
        case text(String)
        case flag(Bool)
        case null
    }

    // Where a dialog's page shows: `content` the rect of the window's content, or with `rect` a page shown in a part of
    // it, `content` the rect of what shows the page (the window's content, or a region's rect for a page laid in a
    // region's child) and `rect` the page's in `content`'s coordinates.
    public struct At {
        public var window: Window
        public var content: Rect
        public var rect: Rect?

        public init(window: Window, content: Rect, rect: Rect? = nil) {
            self.window = window
            self.content = content
            self.rect = rect
        }
    }

    // Where the parts of a dialog are drawn, in its window's coordinates.
    public struct Parts: Equatable {
        public var card: Rect
        public var from: Rect
        public var message: Rect
        // How many lines the message takes.
        public var lines: Int
        public var field: Rect?
        // Each button, left to right.
        public var buttons: [(name: String, label: String, rect: Rect)]

        public static func == (parts: Parts, other: Parts) -> Bool {
            parts.card == other.card && parts.from == other.from && parts.message == other.message
                && parts.lines == other.lines && parts.field == other.field
                && parts.buttons.elementsEqual(other.buttons) { $0 == $1 }
        }
    }

    // MARK: - Property
    // The buttons of each kind, left to right, the last the one Return presses; the one Escape presses; their labels.
    public static var buttons: [Kind: [String]] {
        [.alert: ["ok"], .confirm: ["cancel", "ok"], .prompt: ["cancel", "ok"], .leave: ["stay", "leave"]]
    }
    public static var escaped: [Kind: String] { [.confirm: "cancel", .prompt: "cancel", .leave: "stay"] }
    public static var labels: [String: String] { ["ok": "OK", "cancel": "Cancel", "leave": "Leave", "stay": "Stay"] }

    // The card: at most this wide, this far from the rect's sides and top, its padding, a line of text, the most lines
    // of the message, about how wide a character of it is, the field's height; and a button's size and gap.
    public enum Card {
        public static var width: Double { 320 }
        public static var margin: Double { 16 }
        public static var padding: Double { 16 }
        public static var line: Double { 18 }
        public static var lines: Int { 6 }
        public static var glyph: Double { 7 }
        public static var field: Double { 32 }
    }

    public enum Button {
        public static var width: Double { 76 }
        public static var height: Double { 32 }
        public static var gap: Double { 8 }
    }

    public var ask: Ask
    public var window: Window
    public var rect: Rect
    public var whole: Bool
    public var kind: Kind
    public var message: String
    public var value: String
    public var from: String

    // MARK: - Public
    // Where the parts are drawn: the card at the top centre of its rect, the line that names who asks (`from`), the
    // message, the field of a prompt, and each button.
    public var parts: Parts {
        let width = max(0, min(Card.width, rect.width - 2 * Card.margin))
        let inner = width - 2 * Card.padding
        let x = rect.x + (rect.width - width) / 2
        let top = rect.y + Card.margin
        let from = Rect(x: x + Card.padding, y: top + Card.padding, width: inner, height: Card.line)
        let wide = (Double(message.utf16.count) * Card.glyph / (inner == 0 ? 1 : inner)).rounded(.up)
        let lines = min(Card.lines, max(1, Int(wide)))
        let said = Rect(x: from.x, y: from.y + Card.line + 4, width: inner, height: Double(lines) * Card.line)
        let field = kind == .prompt
            ? Rect(x: from.x, y: said.y + said.height + 12, width: inner, height: Card.field)
            : nil
        let above = field ?? said
        let row = above.y + above.height + 16
        let names = Self.buttons[kind] ?? []
        let buttons = names.enumerated().map { at, name in
            let after = Double(names.count - at)
            let rect = Rect(
                x: x + width - Card.padding - after * Button.width - (after - 1) * Button.gap,
                y: row,
                width: Button.width,
                height: Button.height
            )
            return (name: name, label: Self.labels[name] ?? name, rect: rect)
        }
        let card = Rect(x: x, y: top, width: width, height: row + Button.height + Card.padding - top)
        return Parts(card: card, from: from, message: said, lines: lines, field: field, buttons: buttons)
    }

    // The part at `point`, in its window's coordinates: "dialog-" and a button's name, "dialog-field", or "dialog"
    // anywhere else over its rect.
    public func partAt(_ point: Point) -> String {
        let holds = { (rect: Rect) in
            point.x >= rect.x && point.y >= rect.y && point.x < rect.x + rect.width && point.y < rect.y + rect.height
        }
        let parts = parts
        if let button = parts.buttons.first(where: { holds($0.rect) }) { return "dialog-\(button.name)" }
        return parts.field.map(holds) == true ? "dialog-field" : "dialog"
    }

    // What a dialog of `kind` holding `value` is answered by its part `part` (partAt) pressed, or nil for a part that
    // answers nothing: `ok` done, true, or a prompt's text, `cancel` false or null, `leave` true and `stay` false.
    public static func answerOf(_ kind: Kind, value: String = "", _ part: String) -> Answer? {
        let name = part.hasPrefix("dialog-") ? String(part.dropFirst("dialog-".count)) : part
        guard buttons[kind]?.contains(name) == true else { return nil }
        switch name {
        case "ok": return kind == .prompt ? .text(value) : .flag(true)
        case "cancel": return kind == .prompt ? .null : .flag(false)
        default: return .flag(name == "leave")
        }
    }

    // The part of a dialog of `kind` a key presses: Return the last button, OK or Leave, Escape Cancel or Stay; or nil.
    public static func keyed(_ kind: Kind, _ key: String) -> String? {
        if key == "Enter" { return buttons[kind]?.last.map { "dialog-\($0)" } }
        return key == "Escape" ? escaped[kind].map { "dialog-\($0)" } : nil
    }

    // Whether a dialog covers a page of the window it stands in, `asked` whether that page asked it: a dialog of the
    // window's content covers every page laid over it, any other the page that waits on it alone.
    public static func covers(whole: Bool, asked: Bool) -> Bool {
        asked || whole
    }
}

// The dialogs up, by window, and where each stands in its window, in the order they were asked.
public struct Dialogs<Ask: Hashable, Window: Hashable> {
    public typealias Up = Dialog<Ask, Window>

    // MARK: - Property
    private var up: [Up] = []

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // The dialog asked, where `at` places it, kept up: answers it, or nil where it stands nowhere, to be refused: in no
    // window, shown outside what shows it, or asked twice.
    public mutating func ask(
        _ ask: Ask,
        kind: Up.Kind,
        message: String,
        value: String,
        from: String,
        at: Up.At?
    ) -> Up? {
        guard let place = Self.placeOf(at), of(ask) == nil else { return nil }
        let dialog = Up(
            ask: ask,
            window: place.window,
            rect: place.rect,
            whole: place.whole,
            kind: kind,
            message: message,
            value: value,
            from: from
        )
        up.append(dialog)
        return dialog
    }

    // The page of dialog `ask` shows somewhere else now: it stands where `at` places it. Where that is nowhere, the
    // page still waits on it, so it stays where it was. Answers it, or nil for no dialog up.
    public mutating func move(_ ask: Ask, _ at: Up.At?) -> Up? {
        guard let index = index(ask) else { return nil }
        guard let place = Self.placeOf(at) else { return up[index] }
        up[index].window = place.window
        up[index].rect = place.rect
        up[index].whole = place.whole
        return up[index]
    }

    // The text of prompt `ask` is `text` now, as a seat typed it. Answers the dialog, or nil for no prompt up.
    public mutating func type(_ ask: Ask, _ text: String) -> Up? {
        guard let index = index(ask), up[index].kind == .prompt else { return nil }
        up[index].value = text
        return up[index]
    }

    // Dialog `ask` is up no more. Answers whether it was.
    public mutating func withdraw(_ ask: Ask) -> Bool {
        guard let index = index(ask) else { return false }
        up.remove(at: index)
        return true
    }

    // The dialog `ask` up, or nil.
    public func of(_ ask: Ask) -> Up? {
        index(ask).map { up[$0] }
    }

    // The dialogs up in `window`, in the order they were asked.
    public func inWindow(_ window: Window) -> [Up] {
        up.filter { $0.window == window }
    }

    // MARK: - Private
    private func index(_ ask: Ask) -> Int? {
        up.firstIndex { $0.ask == ask }
    }

    // Where `at` places a dialog, or nil: over the content, or over the page's rect cut to it.
    private static func placeOf(_ at: Up.At?) -> (window: Window, rect: Rect, whole: Bool)? {
        guard let at, isRect(at.content) else { return nil }
        let content = at.content
        guard let part = at.rect else { return (at.window, content, true) }
        guard isRect(part) else { return nil }
        let x = max(content.x + part.x, content.x)
        let y = max(content.y + part.y, content.y)
        let width = min(content.x + part.x + part.width, content.x + content.width) - x
        let height = min(content.y + part.y + part.height, content.y + content.height) - y
        guard width > 0, height > 0 else { return nil }
        return (at.window, Rect(x: x, y: y, width: width, height: height), false)
    }

    private static func isRect(_ rect: Rect) -> Bool {
        [rect.x, rect.y, rect.width, rect.height].allSatisfy(\.isFinite) && rect.width > 0 && rect.height > 0
    }
}
