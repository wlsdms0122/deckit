//
//  Reading.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// How the desktop reads as text, from the same content it reads as data: a line a thing, two spaces a level, each
// `<kind> ["<name>"] [<words>] [[<state>, ...]] [(<counts>)] [<ref>]`. What was left out is counted on the line that
// holds it, and each line ends in the ref that reads further.
public enum Reading {
    // A seat: its id, its user's name, its colour's name where it has one, where its pointer is once it was anywhere,
    // its key window, and whether it is the asker's.
    public struct Seat: Hashable, Sendable {
        // MARK: - Property
        public var id: String
        public var name: String
        public var colour: String?
        public var at: Point?
        public var key: String?
        public var you: Bool

        // MARK: - Initializer
        public init(
            id: String,
            name: String,
            colour: String? = nil,
            at: Point? = nil,
            key: String? = nil,
            you: Bool = false
        ) {
            self.id = id
            self.name = name
            self.colour = colour
            self.at = at
            self.key = key
            self.you = you
        }
    }

    // A window or a panel window: its `kind`, id, title, mod, a panel's edge, its frame, the seats whose keyboard it
    // holds, or nil where it holds none's, and how it is on the asker's screen.
    public struct Window: Hashable, Sendable {
        // MARK: - Property
        public var kind: String
        public var id: String
        public var title: String
        public var mod: String
        public var edge: String?
        public var frame: Rect
        public var key: [String]?
        public var minimized: Bool
        public var zoomed: Bool
        public var tile: String?

        // MARK: - Initializer
        public init(
            kind: String,
            id: String,
            title: String,
            mod: String,
            edge: String? = nil,
            frame: Rect,
            key: [String]? = nil,
            minimized: Bool = false,
            zoomed: Bool = false,
            tile: String? = nil
        ) {
            self.kind = kind
            self.id = id
            self.title = title
            self.mod = mod
            self.edge = edge
            self.frame = frame
            self.key = key
            self.minimized = minimized
            self.zoomed = zoomed
            self.tile = tile
        }
    }

    // One element a document shows, or a part the shell draws, `depth` levels under what holds it: a name cut short
    // to `name` has `length`, its whole length; `items`, `inView` and `below` count what was left out.
    public struct Element: Hashable, Sendable {
        // MARK: - Property
        public var role: String
        public var name: String?
        public var length: Int?
        public var states: [String]
        public var items: Int?
        public var inView: Int?
        public var below: Int?
        public var ref: String?
        public var depth: Int

        // MARK: - Initializer
        public init(
            role: String,
            name: String? = nil,
            length: Int? = nil,
            states: [String] = [],
            items: Int? = nil,
            inView: Int? = nil,
            below: Int? = nil,
            ref: String? = nil,
            depth: Int = 0
        ) {
            self.role = role
            self.name = name
            self.length = length
            self.states = states
            self.items = items
            self.inView = inView
            self.below = below
            self.ref = ref
            self.depth = depth
        }
    }

    // A document a window shows: its number, the part of the window it is, a child's mod, its size, and its lines.
    public struct Document: Hashable, Sendable {
        // MARK: - Property
        public var document: Int
        public var part: String
        public var name: String?
        public var size: Size
        public var lines: [Element]

        // MARK: - Initializer
        public init(document: Int, part: String, name: String? = nil, size: Size, lines: [Element] = []) {
            self.document = document
            self.part = part
            self.name = name
            self.size = size
            self.lines = lines
        }
    }

    // What is selected under a node: a field's from one offset to another, or editable content's by the text line and
    // the column it ends at, where known, with how much is selected.
    public enum Selection: Hashable, Sendable {
        public struct End: Hashable, Sendable {
            public var line: Int
            public var column: Int
        }

        case field(start: Int, end: Int)
        case content(end: End?, length: Int)
    }

    // How far a node is scrolled, of how much.
    public struct Scroll: Hashable, Sendable {
        public var top: Double
        public var height: Double
    }

    // The desktop: its size, the mark, the seats, the windows front to back in the asker's order, and the panels.
    public struct Desktop: Hashable, Sendable {
        public var size: Size
        public var mark: Int
        public var seats: [Seat]
        public var windows: [Window]
        public var panels: [Window]
    }

    // A window as it is read: its own line, the mark, the parts the shell draws, and the documents it shows.
    public struct Outline: Hashable, Sendable {
        public var window: Window
        public var mark: Int
        public var parts: [Element]
        public var documents: [Document]
    }

    // What is under one ref: its element, where it is on the desktop or its size, how far it is scrolled, the lines
    // under it, how many were left out, and what is selected.
    public struct Node: Hashable, Sendable {
        // MARK: - Property
        public var node: Element
        public var rect: Rect?
        public var size: Size?
        public var scroll: Scroll?
        public var lines: [Element]
        public var more: Int
        public var selection: Selection?

        // MARK: - Initializer
        public init(
            node: Element,
            rect: Rect? = nil,
            size: Size? = nil,
            scroll: Scroll? = nil,
            lines: [Element] = [],
            more: Int = 0,
            selection: Selection? = nil
        ) {
            self.node = node
            self.rect = rect
            self.size = size
            self.scroll = scroll
            self.lines = lines
            self.more = more
            self.selection = selection
        }
    }

    // A line that reads otherwise since a mark: `kind` is `+` for a line that is new, `~` for a line as it reads now,
    // `-` for the ref of what is gone.
    public struct Change: Hashable, Sendable {
        public var kind: String
        public var line: String
    }

    // MARK: - Public
    public static func seatLine(_ seat: Seat) -> String {
        joined(
            "seat",
            seat.id,
            quoted(seat.name),
            seat.colour,
            seat.at.map { "at \(pointOf($0.x, $0.y))" },
            seat.key.map { "key \($0)" },
            seat.you ? "(you)" : nil
        )
    }

    public static func windowLine(_ window: Window) -> String {
        let states = [
            window.key.map { (["key"] + $0).joined(separator: " ") },
            window.minimized ? "minimized" : nil,
            window.zoomed ? "zoomed" : nil,
            window.tile.map { "tile \($0)" }
        ]
        let frame = window.frame
        return joined(
            window.kind,
            window.id,
            quoted(window.title),
            window.mod,
            window.edge,
            "at \(pointOf(frame.x, frame.y))",
            sizeOf(frame.size),
            bracketed(states)
        )
    }

    // A name cut short ends in an ellipsis and its whole length.
    public static func elementLine(_ element: Element) -> String {
        let cut = (element.length ?? 0) != 0
        let counts = [
            element.items.map { "\($0) items" },
            element.inView.map { "\($0) in view" },
            element.below.map { "\($0) elements below" }
        ].compactMap { $0 }
        return joined(
            element.role,
            element.name.map { quoted(cut ? "\($0)…" : $0) },
            cut ? element.length.map { "(\($0))" } : nil,
            bracketed(element.states),
            counts.isEmpty ? nil : "(\(counts.joined(separator: ", ")))",
            element.ref
        )
    }

    public static func documentLine(_ document: Document) -> String {
        joined("document", String(document.document), document.part, document.name.map(quoted), sizeOf(document.size))
    }

    public static func desktop(_ desktop: Desktop) -> String {
        (
            ["desktop \(sizeOf(desktop.size)) mark \(desktop.mark)"]
                + desktop.seats.map(seatLine)
                + desktop.windows.map(windowLine)
                + desktop.panels.map(windowLine)
        ).joined(separator: "\n")
    }

    // Its own line with the mark, the parts the shell draws, then each document it shows as an outline.
    public static func window(_ outline: Outline) -> String {
        (
            ["\(windowLine(outline.window)) mark \(outline.mark)"]
                + outline.parts.map { indented(1, elementLine($0)) }
                + outline.documents.flatMap { document in
                    [indented(1, documentLine(document))]
                        + document.lines.map { indented(2 + $0.depth, elementLine($0)) }
                }
        ).joined(separator: "\n")
    }

    public static func node(_ node: Node) -> String {
        let place = node.rect.map { "at \(pointOf($0.x, $0.y)) \(sizeOf($0.size))" } ?? node.size.map(sizeOf)
        let scroll = node.scroll.map { "scroll \(Int($0.top.halfUp)) of \(Int($0.height.halfUp))" }
        return (
            [joined(elementLine(node.node), place, scroll)]
                + node.lines.map { indented($0.depth, elementLine($0)) }
                + (node.more != 0 ? [indented(1, "... \(node.more) more")] : [])
                + (node.selection.map { [indented(1, selectionLine($0))] } ?? [])
        ).joined(separator: "\n")
    }

    public static func changes(from: Int, to: Int, _ entries: [Change]) -> String {
        (["changes \(from) to \(to)"] + entries.map { "\($0.kind) \($0.line)" }).joined(separator: "\n")
    }

    // MARK: - Private
    private static func selectionLine(_ selection: Selection) -> String {
        switch selection {
        case let .field(start, end):
            return start == end ? "selection \(start)" : "selection \(start) to \(end)"

        case let .content(end, length):
            return joined(
                "selection",
                end.map { "\($0.line):\($0.column)" },
                length != 0 ? "(\(length) selected)" : nil
            )
        }
    }

    // The text as JSON writes a string.
    private static func quoted(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }

    private static func joined(_ parts: String?...) -> String {
        parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func bracketed(_ states: [String?]) -> String? {
        let words = states.compactMap { $0 }.filter { !$0.isEmpty }
        return words.isEmpty ? nil : "[\(words.joined(separator: ", "))]"
    }

    private static func pointOf(_ x: Double, _ y: Double) -> String {
        "\(Int(x.halfUp)),\(Int(y.halfUp))"
    }

    private static func sizeOf(_ size: Size) -> String {
        "\(Int(size.width.halfUp))x\(Int(size.height.halfUp))"
    }

    private static func indented(_ depth: Int, _ line: String) -> String {
        String(repeating: "  ", count: depth) + line
    }
}
