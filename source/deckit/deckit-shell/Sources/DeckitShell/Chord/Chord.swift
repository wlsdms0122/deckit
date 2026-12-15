//
//  Chord.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// The shell's own keys and how a chord reads. A chord is a keystroke: `code` as a keyboard event names the key, and the
// modifiers held with it.
public enum Chord {
    // A modifier, as a keyboard event names it.
    public enum Modifier: String, CaseIterable, Sendable {
        // In the order a chord writes them.
        case control
        case alt
        case shift
        case meta

        // MARK: - Property
        // The modifier as a chord writes it.
        public var symbol: String {
            switch self {
            case .control: "⌃"
            case .alt: "⌥"
            case .shift: "⇧"
            case .meta: "⌘"
            }
        }
    }

    // A keystroke as it is kept and compared: its key and the modifiers it holds.
    public struct Keystroke: Hashable, Sendable {
        // MARK: - Property
        public var code: String
        public var meta: Bool
        public var control: Bool
        public var alt: Bool
        public var shift: Bool

        // MARK: - Initializer
        public init(code: String, meta: Bool = false, control: Bool = false, alt: Bool = false, shift: Bool = false) {
            self.code = code
            self.meta = meta
            self.control = control
            self.alt = alt
            self.shift = shift
        }

        // MARK: - Public
        // Whether it holds `modifier`.
        public func holds(_ modifier: Modifier) -> Bool {
            switch modifier {
            case .control: control
            case .alt: alt
            case .shift: shift
            case .meta: meta
            }
        }
    }

    // One of the shell's keys: `id`, `name` as a person reads it, and `keystroke`, its default chord.
    public struct Key: Hashable, Sendable {
        public var id: String
        public var name: String
        public var keystroke: Keystroke
    }

    // Which way a key event goes.
    public enum EventType: String, Sendable {
        case down
        case up
    }

    // Where a chord a mod takes works, by the permission it holds for it: in every page of the app, or in every app
    // too.
    public enum Scope: String, CaseIterable, Sendable {
        case app
        case global

        // MARK: - Property
        public var permission: String {
            switch self {
            case .app: "deckit.app-keys"
            case .global: "system.global-keys"
            }
        }
    }

    // The shell's own keys, in the order a person reads them. The tiles' keys are Control and Option, under one hand,
    // with an arrow for a half, the whole and the way back, and for a quarter the letter at its corner of the square
    // U, I, J, K. The spaces' keys are Control and an arrow to the space that way.
    public static let keys: [Key] = [
        key("closeWindow", "Close Window", Keystroke(code: "KeyW", meta: true)),
        key("minimizeWindow", "Minimize Window", Keystroke(code: "KeyM", meta: true)),
        key("cycleWindows", "Cycle Through Windows", Keystroke(code: "Backquote", meta: true)),
        key("tileLeft", "Tile Window to Left Half", tiling("ArrowLeft")),
        key("tileRight", "Tile Window to Right Half", tiling("ArrowRight")),
        key("tileFill", "Tile Window to Fill", tiling("ArrowUp")),
        key("tileTopLeft", "Tile Window to Top Left Quarter", tiling("KeyU")),
        key("tileTopRight", "Tile Window to Top Right Quarter", tiling("KeyI")),
        key("tileBottomLeft", "Tile Window to Bottom Left Quarter", tiling("KeyJ")),
        key("tileBottomRight", "Tile Window to Bottom Right Quarter", tiling("KeyK")),
        key("restoreWindow", "Restore Window", tiling("ArrowDown")),
        key("nextSpace", "Next Space", Keystroke(code: "ArrowRight", control: true)),
        key("previousSpace", "Previous Space", Keystroke(code: "ArrowLeft", control: true))
    ]

    // A key that is no letter or digit, by its code, as a chord writes it.
    private static let writtenKeys: [String: String] = [
        "Backslash": "\\",
        "BracketLeft": "[",
        "BracketRight": "]",
        "Comma": ",",
        "Period": ".",
        "Slash": "/",
        "Semicolon": ";",
        "Quote": "'",
        "Backquote": "`",
        "Minus": "-",
        "Equal": "=",
        "Space": "Space",
        "Enter": "↩",
        "Tab": "⇥",
        "Escape": "⎋",
        "Backspace": "⌫",
        "Delete": "⌦",
        "ArrowUp": "↑",
        "ArrowDown": "↓",
        "ArrowLeft": "←",
        "ArrowRight": "→"
    ]

    // The modifier each key that is one holds, by its code.
    private static let modifierKeys: [String: Modifier] = [
        "ControlLeft": .control,
        "ControlRight": .control,
        "AltLeft": .alt,
        "AltRight": .alt,
        "ShiftLeft": .shift,
        "ShiftRight": .shift,
        "MetaLeft": .meta,
        "MetaRight": .meta
    ]

    // The keystroke `value` is, its five members alone, or nil for what has no code.
    public static func keystrokeOf(_ value: JSONValue) -> Keystroke? {
        guard let code = value["code"]?.string, !code.isEmpty else { return nil }
        let held = { (name: String) in truthy(value[name]) }
        return Keystroke(
            code: code, meta: held("meta"), control: held("control"), alt: held("alt"), shift: held("shift")
        )
    }

    // A keystroke as a person reads it: its modifiers, then its key, as `⌃⌘[`.
    public static func written(_ keystroke: Keystroke) -> String {
        let held = Modifier.allCases.filter(keystroke.holds).map(\.symbol).joined()
        let code = keystroke.code
        let name = writtenKeys[code] ?? ["Key", "Digit"].lazy
            .filter { code.hasPrefix($0) && code.count > $0.count }
            .map { String(code.dropFirst($0.count)) }
            .first ?? code
        return held + name
    }

    // Whether a keyboard holds none of the modifiers of `keystroke` once its key event is, `type` the way it goes,
    // `code` its key and `modifiers` those it says are held: a modifier's own key held as it goes down and not as it
    // goes up, whatever the event says of it.
    public static func letGo(_ keystroke: Keystroke, type: EventType, code: String, modifiers: Set<Modifier>) -> Bool {
        var held = modifiers
        if let own = modifierKeys[code] {
            switch type {
            case .down: held.insert(own)
            case .up: held.remove(own)
            }
        }
        return Modifier.allCases.allSatisfy { !keystroke.holds($0) || !held.contains($0) }
    }

    // Whether the modifier key at the code of a change of the modifiers went down: its modifier among those the
    // change says are held.
    public static func wentDown(_ keystroke: Keystroke) -> Bool {
        modifierKeys[keystroke.code].map(keystroke.holds) ?? false
    }

    // Whether the key at `code` is a modifier's own.
    public static func isModifier(_ code: String) -> Bool {
        modifierKeys[code] != nil
    }

    // Whether a chord holds a modifier.
    public static func modified(_ keystroke: Keystroke) -> Bool {
        Modifier.allCases.contains(where: keystroke.holds)
    }

    // The chords the person set, as the shell's state kept them: a key's id -> its keystroke, or nil for none. What is
    // no key of the shell's, or no keystroke, is left out.
    public static func keptOf(_ read: JSONValue) -> [String: Keystroke?] {
        var kept: [String: Keystroke?] = [:]
        for key in keys {
            guard let value = read[key.id] else { continue }
            if value == .null {
                kept.updateValue(nil, forKey: key.id)
            } else if let keystroke = keystrokeOf(value) {
                kept[key.id] = keystroke
            }
        }
        return kept
    }

    // The permission a chord taken works by, of what asks to take it: the permission of the scope it names, and the
    // scope `app`'s for what names none.
    public static func permissionOf(_ asked: JSONValue) -> String {
        (asked["scope"]?.string.flatMap(Scope.init(rawValue:)) ?? .app).permission
    }

    private static func key(_ id: String, _ name: String, _ keystroke: Keystroke) -> Key {
        Key(id: id, name: name, keystroke: keystroke)
    }

    private static func tiling(_ code: String) -> Keystroke {
        Keystroke(code: code, control: true, alt: true)
    }

    // Whether `value` counts as held: false, zero, an empty text, null and none do not.
    private static func truthy(_ value: JSONValue?) -> Bool {
        switch value {
        case let .bool(bool): bool
        case let .number(number): number != 0 && !number.isNaN
        case let .string(text): !text.isEmpty
        case .array, .object: true
        case .null, nil: false
        }
    }
}
