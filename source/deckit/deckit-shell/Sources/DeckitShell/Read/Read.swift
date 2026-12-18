//
//  Read.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import Foundation
import Deck
import DeckitSystem
import DeckitWeb

// What a seat reads of the desktop, served as `seat/read`: the desktop, a window, or a node, as text or, `format`
// json, as data, each with the mark; what changed since a mark; or a picture (Read+Picture). The desktop reads its
// size, the seats and the windows front to back in the seat's order, then the panel windows; a window, its parts the
// shell draws and the documents it shows. Refs: a window is `w<id>`, its parts `w<id>.close`, `.minimize`, `.zoom`,
// `.bar`, `.edge.<name>` and its dialog's `.dialog.<part>`, and an element `<document>.<n>`, the same for every seat:
// `n` as the reader numbers the element, and `<document>` a count given a document as a seat is first told of it, in
// the order it is listed, whichever page answered first. A page that waits on its dialog is not read. A ref of no part
// names an element of a document, refused GONE where no document has it.
@MainActor
final class Read {
    // A part the shell draws of a window: its line and where it is on the desktop.
    struct Part {
        let line: Reading.Element
        let rect: Rect
    }

    // MARK: - Property
    // What a seat reads, by the name it asks it by.
    private static let levels = ["desktop", "window", "node", "changes", "picture"]
    // The knobs of a reading that count.
    private static let counts = ["depth", "items", "text", "lines"]
    // The knobs a reading hands the readers.
    private static let knobs: Set<JSONName> = ["depth", "roles", "all", "items", "text", "lines"]
    // The buttons of a title bar, as they read.
    private static let buttons: [Layout.Button: String] = [.close: "Close", .minimize: "Minimize", .zoom: "Zoom"]
    // How many characters of a field's value read, at most.
    private static let valueLength = 40

    let desktop: Desktop
    let pages: PageRead
    let shown: @MainActor (AnyObject) -> Bool
    let names: @MainActor () async -> [String: String]
    // The mark: one count for the desktop.
    var mark = 0
    // A document's number as `PageRead` has it -> its page, the mark and count it was first read at, and the marks it
    // changed at, each with its count.
    var documents: [Int: Noted] = [:]
    // A page -> the number of the document it shows.
    let numbers = NSMapTable<AnyObject, NSNumber>(keyOptions: .weakMemory, valueOptions: .strongMemory)
    // Seat id -> ref -> its desktop line and the marks it was first read at and changed at.
    var tracks: [String: [String: Track]] = [:]
    // Seat id -> ref -> the mark it last went at: what went from a seat's desktop, or from every seat's under nil.
    var gone: [String?: [String: Int]] = [nil: [:]]
    // Whether the desktop is settled again as this turn of the main actor ends, with the names asked then.
    var settling = false
    // The name of each mod, by its id, as last asked.
    var named: [String: String] = [:]
    // Whether the seats are told of the mark as the next frame is due.
    var telling = false
    // What tells the seats the mark the desktop is at.
    var tell: @MainActor (Int) -> Void = { _ in }
    // Whether a page waits on its dialog.
    var waits: @MainActor (AnyObject) -> Bool = { _ in false }
    // A document's number as `PageRead` has it -> the number a seat was told of it, and back; the last told.
    var given: [Int: Int] = [:]
    var taken: [Int: Int] = [:]
    var last = 0

    // MARK: - Initializer
    // `pages`: the readers of the pages heard, `shown` whether a window or a panel window shows a page, and `names`
    // the name of each mod, by its id. The mark goes up as the desktop changes and as a shown page's reader seals a
    // count.
    init(
        desktop: Desktop,
        pages: PageRead,
        shown: @escaping @MainActor (AnyObject) -> Bool,
        names: @escaping @MainActor () async -> [String: String]
    ) {
        self.desktop = desktop
        self.pages = pages
        self.shown = shown
        self.names = names
        _ = pages.listen { [weak self] heard in
            if shown(heard.page) { self?.noted(heard.page, heard.document, heard.count) }
        }
        _ = desktop.onChange { [weak self] in self?.changed() }
    }

    // MARK: - Public
    // A reading `query` asks for `seat`: `of` its level, `window` the window a window's reading names, `ref` what a
    // node's names, and `format` text or json; or the `changes` since a mark. Answers `{ text, mark }` or
    // `{ data, mark }`, `data` the reading with the mark. A level there is none of, a format there is none of, a key
    // the level needs missing and a count that is no count are refused INVALID_ARGUMENT.
    func answer(_ seat: String, _ query: [JSONName: JSONValue]) async throws -> JSONValue {
        let level = query["of"]?.string ?? ""
        guard Self.levels.contains(level) else {
            throw Self.refusal("INVALID_ARGUMENT", "what a seat reads is one of \(Self.levels.joined(separator: ", "))")
        }
        if level == "changes" { return try await changes(seat, since: query["since"]) }
        if level == "picture" { return try await picture(seat, query) }
        let format = Self.given(query["format"]) ?? .string("text")
        guard format == .string("text") || format == .string("json") else {
            throw Self.refusal("INVALID_ARGUMENT", "a reading is as text or json")
        }
        let window = Self.given(query["window"])
        let ref = Self.given(query["ref"])
        if level == "window", window == nil { throw Self.refusal("INVALID_ARGUMENT", "a window is read by its id") }
        if level == "node", ref == nil { throw Self.refusal("INVALID_ARGUMENT", "a node is read by its ref") }
        if let name = Routes.noCount(.object(query), Self.counts) {
            throw Self.refusal("INVALID_ARGUMENT", "\(name) is a count, an integer of 0 or more")
        }
        let names = await self.names()
        settle(names)
        let (text, data): (String, JSONValue)
        switch level {
        case "desktop":
            let read = desktopOf(seat, names: names)
            (text, data) = (Reading.desktop(read), Self.json(read))
        case "window":
            let knobs = query.filter { name, value in Self.knobs.contains(name) && Self.given(value) != nil }
            let read = try await windowOf(seat, try Self.idOf(window ?? .null), names: names, knobs: .object(knobs))
            (text, data) = (Reading.window(read), Self.json(read))
        default:
            let knobs = query.filter { name, value in Self.knobs.contains(name) && Self.given(value) != nil }
            (text, data) = try await nodeOf(seat, ref?.string ?? "", knobs: .object(knobs))
        }
        if format == .string("json") { return .object(["data": data, "mark": .number(Double(mark))]) }

        return .object(["text": .string(text), "mark": .number(Double(mark))])
    }

    // The desktop as `seat` reads it.
    func desktopOf(_ seat: String, names: [String: String]) -> Reading.Desktop {
        let seats = desktop.seatsRead(seat).map { one in
            Reading.Seat(
                id: one.id,
                name: one.name,
                colour: one.colour,
                at: one.at.map { at in Point(x: at.x.halfUp, y: at.y.halfUp) },
                key: one.key.map { "w\($0)" },
                you: one.id == seat
            )
        }
        return Reading.Desktop(
            size: desktop.sizeRead,
            mark: mark,
            seats: seats,
            windows: overlaysOf(names) + desktop.windowsRead(seat).map { Self.factOf($0, names) },
            panels: desktop.panelsRead(seat).map { Self.factOf($0, names) }
        )
    }

    // The overlay windows, front to back, each `overlay` with its frame in the desktop's points and the local seat's
    // keyboard where it holds it.
    func overlaysOf(_ names: [String: String]) -> [Reading.Window] {
        desktop.floatingRead().reversed().map { one in
            Reading.Window(
                kind: "overlay",
                id: "w\(one.id)",
                title: one.name ?? names[one.mod].flatMap { $0.isEmpty ? nil : $0 } ?? one.mod,
                mod: one.mod,
                edge: nil,
                frame: one.frame,
                key: one.key ? [Desktop.local] : nil,
                minimized: false,
                zoomed: false,
                tile: nil
            )
        }
    }

    // The desktop's lines by ref, in the order they read; `held` as they are held against what was read before, a
    // seat's line without where its pointer is and whose it is.
    func linesOf(_ read: Reading.Desktop, held: Bool) -> [(ref: String, text: String)] {
        let seats = read.seats.map { seat in
            var line = seat
            if held { (line.at, line.you) = (nil, false) }
            return (seat.id, Reading.seatLine(line))
        }
        let windows = (read.windows + read.panels).flatMap { window in
            let parts = Int(window.id.dropFirst()).map { id in dialogPartsOf(id, window.frame) } ?? []
            return [(window.id, Reading.windowLine(window))]
                + parts.compactMap { part in part.line.ref.map { ref in (ref, Reading.elementLine(part.line)) } }
        }
        let size = "desktop \(Int(read.size.width))x\(Int(read.size.height))"
        return [("desktop", size)] + seats + windows
    }

    // MARK: - Private
    // The window or panel window `id` as `seat` reads it, refused NOT_FOUND where none is open.
    // The documents are numbered in the order they are listed, as the pages answer in any order.
    private func windowOf(
        _ seat: String,
        _ id: Int,
        names: [String: String],
        knobs: JSONValue
    ) async throws -> Reading.Outline {
        let fact = (desktop.windowRead(id, for: seat) ?? desktop.panelsRead(seat).first { $0.id == id })
            .map { Self.factOf($0, names) }
        guard let window = fact ?? overlaysOf(names).first(where: { $0.id == "w\(id)" }) else {
            throw Self.refusal("NOT_FOUND", "no window \(id) is open")
        }
        let read = desktop.pagesRead(id).compactMap { one in
            (one.page as? any ReadPage).flatMap { page in waits(page) ? nil : (fact: one, page: page) }
        }
        let asked = read.map { one in Task { @MainActor in try? await pages.outline(one.page, knobs) } }
        var outlines: [JSONValue?] = []
        for each in asked { outlines.append(await each.value) }
        let documents = zip(read, outlines).compactMap { one, outline -> Reading.Document? in
            guard let outline, let number = outline["document"]?.finite.map(Int.init) else { return nil }
            noted(one.page, number, Int(outline["count"]?.finite ?? 0))
            let document = toldOf(number)
            let size = Size(width: outline["width"]?.finite ?? 0, height: outline["height"]?.finite ?? 0)
            let lines = (outline["lines"]?.array ?? []).map { line in
                Self.elementOf(line, document: document, seats: one.fact.typing)
            }
            return Reading.Document(document: document, part: one.fact.part, name: one.fact.name, size: size,
                                    lines: lines)
        }
        return Reading.Outline(
            window: window,
            mark: mark,
            parts: partsOf(id, for: seat).map(\.line),
            documents: documents
        )
    }

    // The number a seat is told of the document `PageRead` numbers `document`: the next count where none was.
    func toldOf(_ document: Int) -> Int {
        if let told = given[document] { return told }
        last += 1
        (given[document], taken[last]) = (last, document)
        return last
    }

    // What `ref` names as text and as data: a part the shell draws, with where it is, or an element of a document,
    // with where it is on the desktop, its scroll, the lines under it, its selection and, while it has its document's
    // focus, where its caret and what is selected in it are drawn. Refused GONE for a ref no part or document has.
    private func nodeOf(_ seat: String, _ ref: String, knobs: JSONValue) async throws -> (String, JSONValue) {
        if let part = partOf(ref, for: seat) {
            let node = Reading.Node(node: part.line, rect: part.rect)
            return (Reading.node(node), .object(["node": Self.json(part.line), "rect": Self.json(part.rect),
                                                "mark": .number(Double(mark))]))
        }
        let (page, named, _, fact) = try pageOf(ref)
        let answer = try await pages.node(page, named, knobs)
        let number = Int(answer["document"]?.finite ?? 0)
        noted(page, number, Int(answer["count"]?.finite ?? 0))
        let told = toldOf(number)
        let on = fact.rect
        let moved = { (value: JSONValue?) in
            Self.rectOf(value).map { rect in
                Rect(x: on.x + rect.x, y: on.y + rect.y, width: rect.width, height: rect.height)
            }
        }
        let line = answer["line"] ?? .null
        let lines = answer["lines"]?.array ?? []
        let more = Int(answer["more"]?.finite ?? 0)
        let scroll = answer["scroll"].flatMap { scroll in
            scroll["top"]?.finite.map { top in Reading.Scroll(top: top, height: scroll["height"]?.finite ?? 0) }
        }
        let node = Reading.Node(
            node: Self.elementOf(line, document: told, seats: fact.typing),
            rect: moved(answer["rect"]),
            scroll: scroll,
            lines: lines.map { line in Self.elementOf(line, document: told, seats: []) },
            more: more,
            selection: Self.selectionOf(answer["selection"])
        )
        var data: [JSONName: JSONValue] = [
            "node": Self.toldLine(line, document: told, seats: fact.typing),
            "rect": node.rect.map(Self.json) ?? .null,
            "lines": .array(lines.map { line in Self.toldLine(line, document: told, seats: []) }),
            "mark": .number(Double(mark))
        ]
        if let scroll = answer["scroll"], scroll != .null { data["scroll"] = scroll }
        if more != 0 { data["more"] = .number(Double(more)) }
        if let selection = answer["selection"], selection != .null { data["selection"] = selection }
        if let caret = moved(answer["caret"]) { data["caret"] = Self.json(caret) }
        if let selected = answer["selected"]?.array {
            data["selected"] = .array(selected.compactMap { each in moved(each).map(Self.json) })
        }
        return (Reading.node(node), .object(data))
    }

    // The page whose document has the element `ref` names, the ref as its reader has it, its window and how the
    // window shows it. Refused GONE for a ref no document here has, and REFUSED while its page waits on its dialog.
    func pageOf(_ ref: String) throws -> (page: any ReadPage, ref: String, window: Int, fact: Desktop.PageFact) {
        guard let match = ref.wholeMatch(of: /([0-9]+)\.([0-9]+)/), let told = Int(match.1),
            let document = taken[told], let page = documents[document]?.page,
            let shown = desktop.pageRead(page)
        else { throw Self.refusal("GONE", "nothing read here has that ref") }
        if waits(page) { throw Self.refusal("REFUSED", "its page waits on its dialog, which is answered first") }
        return (page, "\(document).\(match.2)", shown.window, shown.fact)
    }

    // The parts of the normal window `id` as `seat` reads it that are listed: the buttons of its title bar, its bar,
    // named by its title, and its dialog's parts.
    private func partsOf(_ id: Int, for seat: String) -> [Part] {
        guard let window = desktop.windowRead(id, for: seat), let bar = window.bar else { return [] }
        let frame = window.frame
        let buttons = Layout.buttonsOf(bar).map { button, rect in
            Part(
                line: Reading.Element(
                    role: "button",
                    name: Self.buttons[button],
                    states: bar.enabled[button] == true ? [] : ["disabled"],
                    ref: "w\(id).\(button.rawValue)"
                ),
                rect: Rect(x: frame.x + rect.x, y: frame.y + rect.y, width: rect.width, height: rect.height)
            )
        }
        let title = Part(
            line: Reading.Element(role: "titlebar", name: window.title.isEmpty ? nil : window.title, ref: "w\(id).bar"),
            rect: Rect(x: frame.x, y: frame.y, width: frame.width, height: bar.height)
        )
        return buttons + (bar.height > 0 ? [title] : []) + dialogPartsOf(id, frame)
    }

    // The parts of the dialog up last in the normal window `id` at `frame`: who asks and the message as text, a
    // prompt's field with its value, and the buttons left to right, each `w<id>.dialog.<part>`.
    private func dialogPartsOf(_ id: Int, _ frame: Rect) -> [Part] {
        guard let dialog = desktop.dialogRead(id) else { return [] }
        let parts = dialog.parts
        let part = { (role: String, name: String?, states: [String], rect: Rect, at: String) in
            Part(
                line: Reading.Element(role: role, name: name, states: states, ref: "w\(id).dialog.\(at)"),
                rect: Rect(x: frame.x + rect.x, y: frame.y + rect.y, width: rect.width, height: rect.height)
            )
        }
        let field = parts.field.map { rect in [part("textbox", nil, [Self.valueOf(dialog.value)], rect, "field")] }
        let said = [
            part("text", dialog.from, [], parts.from, "from"),
            part("text", dialog.message, [], parts.message, "message")
        ]
        return said + (field ?? [])
            + parts.buttons.map { button in part("button", button.label, [], button.rect, button.name) }
    }

    // A part the shell draws by its ref as `seat` reads it, or nil for a ref that names none.
    func partOf(_ ref: String, for seat: String) -> Part? {
        let named = ref.split(separator: ".", maxSplits: 1).map(String.init)
        guard named.count == 2, named[0].first == "w", let id = Int(named[0].dropFirst()), id >= 0 else { return nil }
        if let part = partsOf(id, for: seat).first(where: { $0.line.ref == ref }) { return part }
        guard named[1].hasPrefix("edge."), let window = desktop.windowRead(id, for: seat),
            let edge = Layout.Edge(rawValue: String(named[1].dropFirst("edge.".count)))
        else { return nil }
        let parts = Layout.partsOf(window.frame)
        guard let band = parts.edges.first(where: { $0.edge == edge })?.rect else { return nil }
        let rect = Rect(x: parts.rect.x + band.x, y: parts.rect.y + band.y, width: band.width, height: band.height)
        return Part(line: Reading.Element(role: "edge", name: edge.rawValue, ref: ref), rect: rect)
    }

    // A window or a panel window's line, titled by its title where its bar is titled, else by the name of its mod.
    private static func factOf(_ fact: Desktop.WindowFact, _ names: [String: String]) -> Reading.Window {
        let titled = fact.bar?.style == .titled && !fact.title.isEmpty
        let named = names[fact.mod].flatMap { $0.isEmpty ? nil : $0 } ?? fact.mod
        return Reading.Window(
            kind: fact.panel ? "panel" : "window",
            id: "w\(fact.id)",
            title: titled ? fact.title : named,
            mod: fact.mod,
            edge: fact.edge,
            frame: fact.frame,
            key: fact.key.isEmpty ? nil : fact.key,
            minimized: fact.minimized,
            zoomed: fact.zoomed,
            tile: fact.tile
        )
    }

    // A window's id from `w<id>` or its digits: refused INVALID_ARGUMENT for any other.
    static func idOf(_ window: JSONValue) throws -> Int {
        let text = window.string ?? window.finite.map { $0 == $0.rounded() ? String(Int($0)) : "" } ?? ""
        let digits = text.hasPrefix("w") ? String(text.dropFirst()) : text
        guard !digits.isEmpty, digits.allSatisfy(\.isASCII), let id = Int(digits), id >= 0 else {
            throw refusal("INVALID_ARGUMENT", "a window is named by its id, as w3")
        }
        return id
    }

    // A field's value as a page's reader reads one: its runs of white space made one space and its ends trimmed, cut
    // to `valueLength` characters, with how many it holds where it is cut.
    private static func valueOf(_ text: String) -> String {
        let whole = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard whole.count > valueLength else { return "value \(Reading.quoted(whole))" }
        return "value \(Reading.quoted("\(whole.prefix(valueLength))…")) (\(whole.count))"
    }

    // A member given, or nil where it is missing or null.
    static func given(_ value: JSONValue?) -> JSONValue? {
        value == .null ? nil : value
    }

    static func refusal(_ kind: String, _ message: String) -> CallError {
        CallError(message, kind: kind, stage: "call")
    }

    private static func json(_ desktop: Reading.Desktop) -> JSONValue {
        let seats = desktop.seats.map { seat -> JSONValue in
            .object([
                "id": .string(seat.id),
                "name": .string(seat.name),
                "colour": seat.colour.map(JSONValue.string) ?? .null,
                "at": seat.at.map { .object(["x": .number($0.x), "y": .number($0.y)]) } ?? .null,
                "key": seat.key.map(JSONValue.string) ?? .null,
                "you": .bool(seat.you)
            ])
        }
        return .object([
            "desktop": .object(["width": .number(desktop.size.width), "height": .number(desktop.size.height)]),
            "seats": .array(seats),
            "windows": .array(desktop.windows.map(json)),
            "panels": .array(desktop.panels.map(json)),
            "mark": .number(Double(desktop.mark))
        ])
    }

    private static func json(_ outline: Reading.Outline) -> JSONValue {
        .object([
            "window": json(outline.window),
            "parts": .array(outline.parts.map { part in json(part) }),
            "documents": .array(outline.documents.map(json)),
            "mark": .number(Double(outline.mark))
        ])
    }

    // A window's own members, a panel window's its edge and no state of the seat's screen.
    private static func json(_ window: Reading.Window) -> JSONValue {
        var members: [JSONName: JSONValue] = [
            "kind": .string(window.kind),
            "id": .string(window.id),
            "title": .string(window.title),
            "mod": .string(window.mod),
            "frame": json(window.frame),
            "key": window.key.map { .array($0.map(JSONValue.string)) } ?? .null
        ]
        if window.kind == "panel" {
            members["edge"] = window.edge.map(JSONValue.string) ?? .null
        } else {
            members["minimized"] = .bool(window.minimized)
            members["zoomed"] = .bool(window.zoomed)
            members["tile"] = window.tile.map(JSONValue.string) ?? .null
        }
        return .object(members)
    }

    private static func json(_ document: Reading.Document) -> JSONValue {
        var members: [JSONName: JSONValue] = [
            "document": .number(Double(document.document)),
            "part": .string(document.part),
            "width": .number(document.size.width),
            "height": .number(document.size.height),
            "lines": .array(document.lines.map { line in json(line, depth: true) })
        ]
        if let name = document.name { members["name"] = .string(name) }
        return .object(members)
    }

    // A line of a document as a reader answered it, its ref in the document `document` as a seat is told it, and the
    // seats whose keys go to the document after `focused`, in the order they sat.
    static func elementOf(_ line: JSONValue, document: Int, seats: [String]) -> Reading.Element {
        let count = { (name: String) in line[name]?.finite.map(Int.init) }
        let states = (line["states"]?.array ?? []).compactMap(\.string).map { state in
            state == "focused" ? ([state] + seats).joined(separator: " ") : state
        }
        let ref = line["ref"]?.string?.split(separator: ".", maxSplits: 1).last.map { "\(document).\($0)" }
        return Reading.Element(
            role: line["role"]?.string ?? "",
            name: line["name"]?.string,
            length: count("length"),
            states: states,
            items: count("items"),
            inView: count("inView"),
            below: count("below"),
            ref: ref,
            depth: count("depth") ?? 0
        )
    }

    private static func json(_ element: Reading.Element, depth: Bool = false) -> JSONValue {
        var members: [JSONName: JSONValue] = [
            "role": .string(element.role),
            "states": .array(element.states.map(JSONValue.string))
        ]
        if let name = element.name { members["name"] = .string(name) }
        if let ref = element.ref { members["ref"] = .string(ref) }
        guard depth else { return .object(members) }
        members["depth"] = .number(Double(element.depth))
        let counts: [JSONName: Int?] = [
            "length": element.length, "items": element.items, "inView": element.inView, "below": element.below
        ]
        for case let (name, count?) in counts { members[name] = .number(Double(count)) }
        return .object(members)
    }

    // A line as a reader answered it, its ref in the document `document` as a seat is told it, and the seats whose
    // keys go to the document after `focused`.
    private static func toldLine(_ line: JSONValue, document: Int, seats: [String]) -> JSONValue {
        guard case var .object(members) = line else { return line }
        if let ref = members["ref"]?.string?.split(separator: ".", maxSplits: 1).last {
            members["ref"] = .string("\(document).\(ref)")
        }
        if !seats.isEmpty, let states = members["states"]?.array {
            let focused = JSONValue.string((["focused"] + seats).joined(separator: " "))
            members["states"] = .array(states.map { state in state == .string("focused") ? focused : state })
        }
        return .object(members)
    }

    // A field's selection `{ start, end }`, or editable content's `{ line, column, length }`.
    private static func selectionOf(_ value: JSONValue?) -> Reading.Selection? {
        guard let value, value != .null else { return nil }
        if let start = value["start"]?.finite, let end = value["end"]?.finite {
            return .field(start: Int(start), end: Int(end))
        }
        let end = value["line"]?.finite.flatMap { line in
            value["column"]?.finite.map { column in Reading.Selection.End(line: Int(line), column: Int(column)) }
        }
        return .content(end: end, length: Int(value["length"]?.finite ?? 0))
    }

    static func rectOf(_ value: JSONValue?) -> Rect? {
        guard let value, let x = value["x"]?.finite, let y = value["y"]?.finite else { return nil }
        return Rect(x: x, y: y, width: value["width"]?.finite ?? 0, height: value["height"]?.finite ?? 0)
    }

    private static func json(_ rect: Rect) -> JSONValue {
        .object([
            "x": .number(rect.x),
            "y": .number(rect.y),
            "width": .number(rect.width),
            "height": .number(rect.height)
        ])
    }
}
