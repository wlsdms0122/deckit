//
//  SurfaceReading.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import Deck

// The reading of a surface's content, its marked parts, answered as a page's reader answers: `outline`, `node`,
// `changes` and `place`, by a call's text. `key` names this reading and `count` rises each time its parts or the part
// with the focus of `view`'s window change, told to `sealed` at most once a frame. A part's number is its ref's, the
// next of this reading in reading order as a call first reads it; a part gone answers `GONE`. A part held in a part
// reads under it, a depth deeper, and one that holds items tells how many and how many of them are in view.
@MainActor
final class SurfaceReading {
    // MARK: - Property
    // The name of the coordinate space a surface's content is measured in, from its top left.
    static let space = "deckit-surface"
    // The role of words a part holds, read with no ref and no state, as a page's reader reads an element's text, but
    // `selectable` where a person can select them, the one state a text part tells.
    static let text = "text"
    static let selectable = "selectable"
    // The roles of a field whose node answers what is selected in it.
    private static let fields: Set<String> = ["textbox", "searchbox", "combobox", "spinbutton"]
    // The roles of a part counted as an item of the part that holds it.
    private static let items: Set<String> = [
        "listitem", "row", "option", "treeitem", "tab", "menuitem", "menuitemcheckbox", "menuitemradio", "cell",
        "gridcell", "columnheader", "rowheader"
    ]

    let key = UUID().uuidString
    private(set) var count = 0
    // The view the content is hosted in: its window's first responder is what has the focus.
    weak var view: NSView?
    private let size: () -> CGSize
    private let sealed: (String, Int) -> Void
    private var parts: [ReadPart] = []
    private var pending: [ReadPart]?
    private var focus: ReadFocus?
    private var told = 0
    private var changed: [Int: Int] = [:] // the count each part last changed at, gone or not
    private var born: [Int: Int] = [:] // the count each part was first read at
    private var numbers: [Int: Int] = [:] // a part's number as its view keeps it -> its number in this reading
    private var last = 0
    private var read = 0 // the last number a call read; one above it is not read yet

    // MARK: - Initializer
    // `size`: the surface's size in points.
    init(size: @escaping () -> CGSize, sealed: @escaping (String, Int) -> Void) {
        self.size = size
        self.sealed = sealed
    }

    // MARK: - Public
    // The parts the content marks now, read once settled.
    func update(_ now: [ReadPart]) {
        pending = now
    }

    // A frame of the surface: what reads otherwise settled, and the count told where it rose since last told.
    func frame() {
        settle()
        guard told != count else { return }
        told = count
        sealed(key, count)
    }

    // What the reader answers `call`, the text of one of its calls; nil for a call it has not. What the content
    // changed before the call is laid first, so the call reads it.
    func answer(_ call: String) -> JSONValue? {
        view?.layoutSubtreeIfNeeded()
        settle()
        given()
        guard let open = call.firstIndex(of: "("), call.hasSuffix(")") else { return nil }
        let inner = call[call.index(after: open) ..< call.index(before: call.endIndex)]
        guard case let .array(arguments)? = try? JSONValue(data: Data("[\(inner)]".utf8)) else { return nil }
        let first = arguments.first
        switch call[..<open] {
        case "outline":
            return outline(Self.knobs(first))

        case "node":
            guard let part = found(first, arguments.dropFirst().first) else { return refused("GONE") }
            return node(part, Self.knobs(arguments.dropFirst(2).first))

        case "changes":
            guard first == .string(key) else { return refused("GONE") }
            return changes(since: arguments.dropFirst().first)

        case "place":
            guard let part = found(first, arguments.dropFirst().first) else { return refused("GONE") }
            return .object(["key": .string(key), "count": .number(Double(count)), "rect": Self.rect(part.frame)])

        default:
            return nil
        }
    }

    // MARK: - Private
    // The counts by part number, each number as `renumbered` gives it; one it gives none is left out.
    private static func renumbered(_ counts: [Int: Int], by renumbered: (Int) -> Int?) -> [Int: Int] {
        Dictionary(
            counts.compactMap { number, at in renumbered(number).map { ($0, at) } },
            uniquingKeysWith: max
        )
    }

    private static func byNumber(_ parts: [ReadPart]) -> [Int: ReadPart] {
        Dictionary(parts.map { ($0.number, $0) }, uniquingKeysWith: { first, _ in first })
    }

    // The parts held in the part numbered `holder`, or in none marked where it is nil, in reading order: each part
    // before what it holds, and that before the part after it.
    private static func ordered(_ parts: [ReadPart], under holder: Int? = nil) -> [ReadPart] {
        let numbers = Set(parts.map(\.number))
        var held: [Int?: [ReadPart]] = [:]
        for part in parts {
            held[part.parent.flatMap { numbers.contains($0) ? $0 : nil }, default: []].append(part)
        }
        func walk(_ holder: Int?) -> [ReadPart] {
            (held[holder] ?? []).flatMap { [$0] + walk($0.number) }
        }
        return walk(holder)
    }

    // How many marked parts hold the part.
    private static func depth(_ part: ReadPart, in parts: [Int: ReadPart]) -> Int {
        var depth = 0
        var holder = part.parent.flatMap { parts[$0] }
        while let each = holder {
            depth += 1
            holder = each.parent.flatMap { parts[$0] }
        }
        return depth
    }

    private static func knobs(_ value: JSONValue?) -> [JSONName: JSONValue] {
        guard case let .object(members)? = value else { return [:] }
        return members
    }

    private static func rect(_ frame: CGRect) -> JSONValue {
        .object([
            "x": .number(Double(frame.minX)),
            "y": .number(Double(frame.minY)),
            "width": .number(Double(frame.width)),
            "height": .number(Double(frame.height))
        ])
    }

    private static func text(_ knobs: [JSONName: JSONValue], or most: Int) -> Int {
        guard case let .number(number)? = knobs["text"] else { return most }
        return Int(number)
    }

    // The parts read now and the part with the focus: a count where either reads otherwise.
    private func settle() {
        let now = pending.map(numbered) ?? parts
        pending = nil
        let before = focus?.number
        focus = focus(in: now)
        let after = focus?.number
        guard now != parts || after != before else { return }
        count += 1
        let was = Self.byNumber(parts)
        let new = Self.byNumber(now)
        for part in now where was[part.number] != part || (part.number == before) != (part.number == after) {
            changed[part.number] = count
            if was[part.number] == nil, born[part.number] == nil { born[part.number] = count }
        }
        for number in was.keys where new[number] == nil { changed[number] = count }
        parts = now
    }

    // The numbers given since a call last read, given anew in reading order as a call reads them; a part gone before
    // then has none.
    private func given() {
        guard last > read else { return }
        var anew: [Int: Int] = [:]
        for part in Self.ordered(parts) where part.number > read && anew[part.number] == nil {
            anew[part.number] = read + anew.count + 1
        }
        let read = self.read
        let renumbered = { (number: Int) -> Int? in number > read ? anew[number] : number }
        numbers = numbers.compactMapValues(renumbered)
        parts = parts.map { part in
            var mine = part
            mine.number = renumbered(part.number) ?? part.number
            mine.parent = part.parent.flatMap(renumbered)
            return mine
        }
        changed = Self.renumbered(changed, by: renumbered)
        born = Self.renumbered(born, by: renumbered)
        focus = focus.map { focus in
            ReadFocus(
                number: renumbered(focus.number) ?? focus.number,
                selection: focus.selection,
                caret: focus.caret,
                selected: focus.selected
            )
        }
        last = read + anew.count
        self.read = last
    }

    // The parts with their numbers in this reading: a part settled first takes the next, in reading order, until a
    // call reads it. A text part keeps its own.
    private func numbered(_ marked: [ReadPart]) -> [ReadPart] {
        for part in Self.ordered(marked) where part.number > 0 && numbers[part.number] == nil {
            last += 1
            numbers[part.number] = last
        }
        return marked.map { part in
            var mine = part
            mine.number = part.number > 0 ? numbers[part.number] ?? part.number : part.number
            mine.parent = part.parent.flatMap { numbers[$0] }
            return mine
        }
    }

    // What has the focus of the window `view` is in: the pressable part that holds it, else the innermost of `parts`
    // the middle of its first responder is in where that is a text editor, and for a field, what the editor selects.
    private func focus(in parts: [ReadPart]) -> ReadFocus? {
        if let held = parts.first(where: \.focused) {
            return ReadFocus(number: held.number, selection: nil, caret: nil, selected: [])
        }
        guard let view, let responder = view.window?.firstResponder as? NSTextView,
            responder.isDescendant(of: view)
        else { return nil }
        let shown = placed(view.convert(responder.visibleRect, from: responder), in: view)
        let middle = CGPoint(x: shown.midX, y: shown.midY)
        guard let part = parts
            .filter({ $0.role != Self.text && $0.frame.contains(middle) })
            .min(by: { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height })
        else { return nil }
        let editor = responder
        guard Self.fields.contains(part.role) else {
            return ReadFocus(number: part.number, selection: nil, caret: nil, selected: [])
        }
        let selection = editor.selectedRange()
        let end = NSRange(location: NSMaxRange(selection), length: 0)
        var caret = drawn(end, of: editor, in: view)
        caret.size.width = 1
        var selected: [CGRect] = []
        var rest = selection
        while rest.length > 0 {
            var actual = NSRange(location: NSNotFound, length: 0)
            let rect = drawn(rest, of: editor, in: view, actual: &actual).intersection(part.frame)
            guard actual.location != NSNotFound, actual.length > 0 else { break }
            if !rect.isEmpty { selected.append(rect) }
            rest = NSRange(location: NSMaxRange(actual), length: max(0, NSMaxRange(rest) - NSMaxRange(actual)))
        }
        return ReadFocus(number: part.number, selection: selection, caret: caret, selected: selected)
    }

    // Where the editor draws the first line of `range`, in the surface's points; `actual` the range it draws there.
    private func drawn(
        _ range: NSRange,
        of editor: NSTextView,
        in view: NSView,
        actual: UnsafeMutablePointer<NSRange>? = nil
    ) -> CGRect {
        let screen = editor.firstRect(forCharacterRange: range, actualRange: actual)
        guard let window = view.window else { return .zero }
        return placed(view.convert(window.convertFromScreen(screen), from: nil), in: view)
    }

    // A rect in `view`'s coordinates, measured from its top left.
    private func placed(_ rect: CGRect, in view: NSView) -> CGRect {
        guard !view.isFlipped else { return rect }
        return CGRect(x: rect.minX, y: view.bounds.height - rect.maxY, width: rect.width, height: rect.height)
    }

    // The part's line, its name cut to `text` characters with its whole `length` where it was cut, `focused` where it
    // has the focus, before its value.
    private func line(_ part: ReadPart, text: Int, depth: Int, away: Bool = false) -> [JSONName: JSONValue] {
        var states = part.states + (away ? ["not in view"] : [])
        if part.number == focus?.number {
            let told = states.firstIndex { $0.hasPrefix("value ") || $0.hasPrefix("text ") } ?? states.endIndex
            states.insert("focused", at: told)
        }
        var line: [JSONName: JSONValue] = [
            "depth": .number(Double(depth)),
            "role": .string(part.role)
        ]
        if !part.name.isEmpty { line["name"] = .string(String(part.name.prefix(text))) }
        if part.role != Self.text {
            line["states"] = .array(states.map(JSONValue.string))
            line["number"] = .number(Double(part.number))
        } else if !part.states.isEmpty {
            line["states"] = .array(states.map(JSONValue.string))
        }
        if part.name.count > text { line["length"] = .number(Double(part.name.count)) }
        let items = parts.filter { $0.parent == part.number && Self.items.contains($0.role) }
        if !items.isEmpty {
            line["items"] = .number(Double(items.count))
            line["inView"] = .number(Double(items.filter(shown).count))
        }
        return line
    }

    private func refused(_ error: String) -> JSONValue {
        .object(["key": .string(key), "count": .number(Double(count)), "error": .string(error)])
    }

    // The part a ref of this reading names: its key and its number.
    private func found(_ asked: JSONValue?, _ number: JSONValue?) -> ReadPart? {
        guard asked == .string(key), case let .number(number)? = number else { return nil }
        return parts.first { $0.number == Int(number) }
    }

    // Whether `part` is in its window and in what the scrollers holding it show.
    private func shown(_ part: ReadPart) -> Bool {
        let window = CGRect(origin: .zero, size: size())
        return part.frame.intersects(part.clip.map { $0.intersection(window) } ?? window)
    }

    // The lines of the parts held in the part numbered `holder`, or of every part where it is nil, at depths from
    // `from`, as `knobs` asks: those shown unless `all`, of `roles` where given, names cut to `text`.
    private func lines(under holder: Int?, from: Int, _ knobs: [JSONName: JSONValue], text: Int) -> [JSONValue] {
        var roles: Set<String>?
        if case let .array(names)? = knobs["roles"] {
            roles = Set(names.compactMap { name in
                guard case let .string(role) = name else { return nil }
                return role
            })
        }
        let all = knobs["all"] == .bool(true)
        let numbered = Self.byNumber(parts)
        return Self.ordered(parts, under: holder)
            .filter { part in (all || shown(part)) && roles.map { $0.contains(part.role) } ?? true }
            .map { part in
                let depth = Self.depth(part, in: numbered) - from
                return JSONValue.object(line(part, text: text, depth: depth))
            }
    }

    private func outline(_ knobs: [JSONName: JSONValue]) -> JSONValue {
        let size = size()
        return .object([
            "key": .string(key),
            "count": .number(Double(count)),
            "width": .number(Double(size.width)),
            "height": .number(Double(size.height)),
            "lines": .array(lines(under: nil, from: 0, knobs, text: Self.text(knobs, or: 80)))
        ])
    }

    // The part's own line, its place, the lines of what it holds a depth under it, and for a field with the focus,
    // what is selected in it, its caret and the rects what is selected is drawn at.
    private func node(_ part: ReadPart, _ knobs: [JSONName: JSONValue]) -> JSONValue {
        let text = Self.text(knobs, or: 200)
        let depth = Self.depth(part, in: Self.byNumber(parts))
        let under = lines(under: part.number, from: depth, knobs, text: text)
        var listed = under
        if case let .number(most)? = knobs["lines"] {
            var texts = 0
            listed = under.filter { line in
                guard case let .object(members) = line, members["role"] == .string(Self.text) else { return true }
                texts += 1
                return texts <= Int(most)
            }
        }
        var answer: [JSONName: JSONValue] = [
            "key": .string(key),
            "count": .number(Double(count)),
            "line": .object(line(part, text: text, depth: 0)),
            "rect": Self.rect(part.frame),
            "lines": .array(listed)
        ]
        if under.count > listed.count { answer["more"] = .number(Double(under.count - listed.count)) }
        if let focus, focus.number == part.number, let selection = focus.selection {
            answer["selection"] = .object([
                "start": .number(Double(selection.location)),
                "end": .number(Double(NSMaxRange(selection)))
            ])
            if let caret = focus.caret { answer["caret"] = Self.rect(caret) }
            if !focus.selected.isEmpty { answer["selected"] = .array(focus.selected.map(Self.rect)) }
        }
        return .object(answer)
    }

    // What reads otherwise since the count `since`: each part changed as it reads now (`~`), each read since (`+`),
    // after them, and each gone (`-`).
    private func changes(since value: JSONValue?) -> JSONValue {
        guard case let .number(number)? = value, number == number.rounded(), number >= 0, Int(number) <= count else {
            return refused("STALE")
        }
        let since = Int(number)
        let now = Self.byNumber(parts)
        var entries: [JSONValue] = []
        var added: [JSONValue] = []
        for (number, at) in changed.sorted(by: { $0.key < $1.key }) where at > since {
            let came = (born[number] ?? 0) > since
            if let part = now[number] {
                var line = line(part, text: 80, depth: Self.depth(part, in: now), away: !shown(part))
                line["kind"] = .string(came ? "+" : "~")
                if came { added.append(.object(line)) } else { entries.append(.object(line)) }
            } else if !came {
                entries.append(.object(["kind": .string("-"), "number": .number(Double(number))]))
            }
        }
        return .object([
            "key": .string(key),
            "from": .number(Double(since)),
            "count": .number(Double(count)),
            "entries": .array(entries + added)
        ])
    }
}
