//
//  Dialogs.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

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
