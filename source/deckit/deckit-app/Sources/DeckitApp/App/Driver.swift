//
//  Driver.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import WebKit
import Deck
import DeckitShell
import DeckitSystem
import DeckitWeb

// Answers a driver on the loopback port `port`, a call `{ id, kind, ... }` a line, with `{ id, value }` or
// `{ id, error }`:
// - `pages`: `[{ id, url }]`, every page open, a mod's page by its mod's id, a surface it opened by `<mod>/<name>`
//   and a web page by its number;
// - `evaluate { page, expression, world }`: the expression's value as JSON, in the page's world or, for `deckit`,
//   in deckit's;
// - `key { page, key, code, modifiers, type }`: the key pressed and let go in the page, or with `type` `down` or `up`
//   only pressed or only let go, the page given the keyboard first, or with no `page` handed to the machine's window
//   of the overlay window that holds the local seat's keyboard, or else to the host window, as a key to the desktop;
// - `mouse { page, type, x, y, button, clicks }`: `down`, `up`, `dragged` or `moved` at the point from the page's
//   top left, a press pressing the window or panel that holds the page, then giving the page the keyboard;
// - `mouseAt { type, x, y, button, clicks }`: the machine's pointer at the point of the host window's content from
//   its top left, handed to the view the hit test of the window on top there finds (the overlay window in front
//   whose frame holds the point, else the host window), or to the view its press reached until the let go;
// - `kill { page }`: the page's web process, or the process that draws a native window's surface view by its
//   surface name, ended by `SIGKILL`, as a crash ends it;
// - `snapshot { page }`: what the page draws, clear where it draws nothing, a PNG in base64; a native window's
//   surface view is a page by its window's surface name, `deckit-window-<id>`, here and in `capture`, its picture the
//   frame its process last told ready;
// - `reload { page }`: the page loaded again;
// - `state { page }`: `{ url, title, loading, canGoBack, canGoForward, blank, camera, microphone, store }`, the page's
//   address and title, whether it loads, can go back or forward, has loaded nothing and captures the camera or the
//   microphone, and the id of its data store, lower case, or null where it keeps the default;
// - `laid`: `{ windows: [{ id, tree }], urls, host }`, every window's views a line each, as WebKit's module writes
//   its tree, a view the stage lays as a page that is no web page marked `part`, every page's address by its id, and
//   the id of the window the desktop is drawn in, or null;
// - `putInput { page, event }`: the event put into a principal's page by its `source`, as the shell puts a seat's
//   input;
// - `pageAt { window, x, y }`: the id of the page a press at the point of the window's content reaches, or null;
// - `windows`: `[{ id, mod, url, rect, key, content, scaled }]`, the local seat's normal windows not minimized, back
//   to front, `rect` its content's on the desktop, `key` whether it is the seat's key window and `content` its
//   content page's id;
// - `panels`: `[{ kind, mod, id, url, rect }]`, the local seat's panel windows, `kind` `window`, then the overlays
//   laid over its windows' pages, `kind` `overlay`, `id` the page's id or null where `pages` has none;
// - `capture { layers, rect, scale }`: a picture of `layers`, each `{ page, frame }` (`page` as `pages` names it) or
//   `{ material, frame, cornerRadius, opacity }` from the bottom, `rect` of them at `scale` pixels a point, a PNG in
//   base64;
// - `strip`: `{ text, height }`, the strip over the desktop, the bar the desktop is told, holding the window's controls
//   alone, so its text is empty;
// - `load { page, url }`: the page loading the address, the load under way stopped first;
// - `drop { page, files, x, y }`: the files at their paths dropped on the page at the point from its top left, a
//   native window's surface view by its surface name given them as the shell gives it files dropped from outside;
// - `drag { page, x, y }`: files held over a native window's surface view by its surface name at the point from its
//   top left, as the shell tells it a drag from outside, or with no point gone from it;
// - `keyWindow`: the id `laid` gives the app's key window, or where the app is not active the window of the overlay
//   the desktop gives the keyboard, or null;
// - `menuRoles`: the main menu's items by their actions, as Electron's role names, lower case;
// - `boxes`: the messages of the machine's boxes held unshown, in the order they were raised;
// - `answer { message, button }`: the held box whose message is `message` answered with its button `button`;
// - `inputTold`: `[{ event, type, page, key, buttons, x }]`, the machine's keys and pointer told since the last call,
//   none at the first, which starts the telling;
// - `process`: the app's process id;
// - `runs`: `[{ mod, state }]`, each mod's latest run and its state, as the core tells the runs;
// - `quit`: the app quitting as a quit from its menu does, the mods stopping first;
// - `restart`: the app restarting as a mod's restart does.
// Input goes to the page's view alone, in the window it is in.
@MainActor
final class Driver {
    private struct Failure: Error, CustomStringConvertible {
        let description: String

        init(_ description: String) {
            self.description = description
        }
    }

    // MARK: - Property
    private static let deckitWorld = WKContentWorld.world(name: "deckit")
    private static let modifiers: [String: NSEvent.ModifierFlags] = [
        "alt": .option, "control": .control, "meta": .command, "shift": .shift
    ]
    // The modifier of each modifier's own key, by its code.
    private static let modifierKeys: [String: NSEvent.ModifierFlags] = [
        "AltLeft": .option, "AltRight": .option, "ControlLeft": .control, "ControlRight": .control,
        "MetaLeft": .command, "MetaRight": .command, "ShiftLeft": .shift, "ShiftRight": .shift
    ]
    // What a key the web names types, where its name is not the text.
    // Electron's menu roles, lower case, by the actions of the items they make.
    private static let roles = [
        "orderFrontStandardAboutPanel:": "about",
        "hide:": "hide",
        "hideOtherApplications:": "hideothers",
        "unhideAllApplications:": "unhide",
        "terminate:": "quit",
        "undo:": "undo",
        "redo:": "redo",
        "cut:": "cut",
        "copy:": "copy",
        "paste:": "paste",
        "pasteAsPlainText:": "pasteandmatchstyle",
        "delete:": "delete",
        "selectAll:": "selectall",
        "performClose:": "close",
        "performMiniaturize:": "minimize",
        "performZoom:": "zoom",
        "arrangeInFront:": "front",
        "toggleFullScreen:": "togglefullscreen"
    ]
    private static let characters = [
        "Enter": "\r", "Tab": "\t", "Backspace": "\u{7F}", "Escape": "\u{1B}",
        "ArrowUp": String(UnicodeScalar(NSUpArrowFunctionKey)!),
        "ArrowDown": String(UnicodeScalar(NSDownArrowFunctionKey)!),
        "ArrowLeft": String(UnicodeScalar(NSLeftArrowFunctionKey)!),
        "ArrowRight": String(UnicodeScalar(NSRightArrowFunctionKey)!)
    ]

    var web: WebPages?
    // The window the desktop is drawn in.
    weak var host: NSWindow?
    private let desktop: Desktop
    private let stage: Stage
    private let input: InputMonitor
    private let machine: HeldMachine
    private let runs: @MainActor () async throws -> [ModRun]
    private let surfaceViews: @MainActor () -> [String: SurfaceView]
    private let modPages: @MainActor () -> [ModPage]
    private var socket: DriverSocket?
    // The machine's input told since `inputTold` was last called, nil until it first is.
    private var told: [JSONValue]?
    // The view `mouseAt`'s last press reached, which takes the pointer until its let go.
    private weak var pressed: NSView?

    // MARK: - Initializer
    init(
        port: UInt16,
        desktop: Desktop,
        stage: Stage,
        input: InputMonitor,
        machine: HeldMachine,
        runs: @escaping @MainActor () async throws -> [ModRun],
        surfaceViews: @escaping @MainActor () -> [String: SurfaceView],
        modPages: @escaping @MainActor () -> [ModPage]
    ) {
        self.desktop = desktop
        self.stage = stage
        self.input = input
        self.machine = machine
        self.runs = runs
        self.surfaceViews = surfaceViews
        self.modPages = modPages
        socket = DriverSocket(port: port, heard: { [weak self] message in self?.answer(message) }, closed: {})
    }

    // MARK: - Public
    func start() {
        socket?.start()
    }

    // MARK: - Private
    private func answer(_ message: JSONValue) {
        guard case let .object(call) = message, let id = call["id"] else { return }
        Task {
            do {
                let value = try await run(call)
                try socket?.say(.object(["id": id, "value": value]))
            } catch {
                try? socket?.say(.object(["id": id, "error": .string("\(error)")]))
            }
        }
    }

    private func run(_ call: [JSONName: JSONValue]) async throws -> JSONValue {
        switch Self.text(call["kind"]) {
        case "pages":
            return .array(pages().map { page in
                .object(["id": page.id, "url": .string(page.view.url?.absoluteString ?? "")])
            })

        case "evaluate":
            let world = Self.text(call["world"]) == "deckit" ? Self.deckitWorld : .page
            return try await evaluate(Self.text(call["expression"]) ?? "", in: view(of: call["page"]), world: world)

        case "key":
            try key(call, into: call["page"].map { try view(of: $0) })
            return .null

        case "strip":
            return .object(["text": .string(""), "height": .number(desktop.bar)])

        case "load":
            try load(call)
            return .null

        case "drop":
            try await drop(call)
            return .null

        case "drag":
            try drag(call)
            return .null

        case "keyWindow":
            return keyWindow().map { .number(Double($0.windowNumber)) } ?? .null

        case "menuRoles":
            return .array(menuRoles())

        case "runs":
            return try await .array(runs().map { run in
                .object(["mod": .string(run.mod), "state": .string(run.state.rawValue)])
            })

        case "boxes":
            return .array(machine.boxes.map { .string($0.message) })

        case "answer":
            machine.answer(Self.text(call["message"]) ?? "", with: Self.text(call["button"]) ?? "")
            return .null

        case "mouse":
            try mouse(call, into: view(of: call["page"]))
            return .null

        case "mouseAt":
            try mouseAt(call)
            return .null

        case "inputTold":
            if told == nil { input.listeners.append { [weak self] event, _ in self?.tell(event) } }
            defer { told = [] }

            return .array(told ?? [])

        case "process":
            return .number(Double(ProcessInfo.processInfo.processIdentifier))

        case "quit":
            NSApp.quit()
            return .null

        case "restart":
            machine.restart()
            return .null

        case "kill":
            if let name = Self.text(call["page"]), let surface = surfaceViews()[name] {
                try end(surface)
                return .null
            }
            try end(view(of: call["page"]))
            return .null

        case "snapshot":
            if let name = Self.text(call["page"]), let surface = surfaceViews()[name] {
                return try await snapshot(surface)
            }
            return try await snapshot(view(of: call["page"]))

        case "reload":
            try view(of: call["page"]).reload()
            return .null

        case "state":
            return try state(of: view(of: call["page"]))

        case "laid":
            return laid()

        case "pageAt":
            return try pageAt(call)

        case "putInput":
            guard case let .object(event)? = call["event"] else { throw Failure("an event is put") }
            try desktop.put(try stagePage(of: call["page"]), event)
            return .null

        case "windows":
            return .array(windows())

        case "panels":
            return .array(panels())

        case "capture":
            return try await capture(call)

        default:
            throw Failure("no call \(call["kind"] ?? .null)")
        }
    }

    private func pages() -> [(id: JSONValue, view: WKWebView)] {
        let mods = modPages().flatMap { page in
            let surfaces = page.surfaces.sorted { $0.key < $1.key }.map { name, surface in
                ("\(page.mod)/\(name)", surface.view)
            }
            return ([(page.mod, page.view)] + surfaces).compactMap { id, view in
                (view as? WKWebView).map { view in (JSONValue.string(id), view) }
            }
        }
        let webs = (web?.ids ?? []).compactMap { id in
            web?.view(of: id).map { view in (JSONValue.number(Double(id)), view) }
        }

        return mods + webs
    }

    // Every page `pages` names, and every native window's surface view by the name `stagePages` gives it: the views
    // the stage lays as a window's content.
    private func laidViews() -> [(id: JSONValue, view: NSView)] {
        let surfaces = surfaceViews().sorted { $0.key < $1.key }.map { name, surface in
            (JSONValue.string(name), surface.view)
        }

        return pages().map { page in (page.id, page.view as NSView) } + surfaces
    }

    private func windows() -> [JSONValue] {
        let open = laidViews()
        return desktop.windowsRead(Desktop.local).reversed().filter { !$0.minimized }.compactMap { fact -> JSONValue? in
            guard let content = desktop.pagesRead(fact.id).first(where: { $0.part == "content" }) else { return nil }

            return .object([
                "id": .number(Double(fact.id)),
                "mod": .string(fact.mod),
                "title": .string(fact.title),
                "url": Self.address(content.page),
                "rect": Self.rect(content.rect),
                "key": .bool(fact.key.contains(Desktop.local)),
                "content": open.first { $0.view === content.page.view }?.id ?? .null,
                "scaled": .bool(false)
            ])
        }
    }

    private func panels() -> [JSONValue] {
        let open = laidViews()
        let windows = desktop.windowsRead(Desktop.local).reversed().filter { !$0.minimized }
        let panels = desktop.panelsRead(Desktop.local)
        let laid = { (kind: String, id: Int, mod: String, part: String) in
            self.desktop.pagesRead(id).filter { $0.part == part }.map { page in
                JSONValue.object([
                    "kind": .string(kind),
                    "mod": .string(mod),
                    "id": open.first { $0.view === page.page.view }?.id ?? .null,
                    "url": Self.address(page.page),
                    "rect": Self.rect(page.rect)
                ])
            }
        }

        return panels.flatMap { laid("window", $0.id, $0.mod, "content") }
            + (windows + panels).flatMap { laid("overlay", $0.id, $0.mod, "overlay") }
            + desktop.floatingNow().flatMap { laid("overlay", $0.id, $0.mod, "overlay") }
    }

    // The app's key window; in an app not active, which has none, the window of the overlay the desktop gives the
    // keyboard, or nil.
    private func keyWindow() -> NSWindow? {
        if let window = NSApp.keyWindow { return window }
        guard let overlay = desktop.floatingNow().first(where: { $0.key }) else { return nil }

        return pages().first { page in desktop.modOf(page.view) == overlay.mod }?.view.window
    }

    private func laid() -> JSONValue {
        let open = pages()
        let views = laidViews()
        let windows = NSApp.windows.compactMap { window in
            window.contentView.map { content in
                JSONValue.object([
                    "id": .number(Double(window.windowNumber)),
                    "tree": .string(tree(of: content, pages: views))
                ])
            }
        }
        let urls = Dictionary(open.map { page in
            (JSONName(Self.name(page.id)), JSONValue.string(page.view.url?.absoluteString ?? ""))
        }) { first, _ in first }

        return .object([
            "windows": .array(windows),
            "urls": .object(urls),
            "host": host.map { .number(Double($0.windowNumber)) } ?? .null
        ])
    }

    private func tree(of view: NSView, pages open: [(id: JSONValue, view: NSView)], depth: Int = 0) -> String {
        let page = open.first { $0.view === view }
        let part = page == nil ? partOf(view) : nil
        let region = (stagePages().first { _, page in page.view === view }?.page ?? part)?.inputRegion
        let material = (view as? MaterialView)?.material ?? (view as? NSVisualEffectView)?.material
        let cut = view.layer.flatMap { $0.masksToBounds && $0.cornerRadius > 0 ? $0.cornerRadius : nil }
        let line = String(repeating: "  ", count: depth)
            + "\(type(of: view)) \(NSStringFromRect(view.frame))\(view.isHidden ? " hidden" : "")"
            + "\(view.isFlipped ? " flipped" : "")"
            + "\(view.window?.firstResponder === view ? " responder" : "")"
            + (cut.map { " radius \($0)" } ?? "")
            + (view.layer.map { CATransform3DIsIdentity($0.transform) ? "" : " scaled" } ?? "")
            + (material.map { " material \($0.rawValue)" } ?? "")
            + (view.alphaValue < 1 ? " alpha \(view.alphaValue)" : "")
            + (page.map { " page \(Self.name($0.id))" } ?? "")
            + (part == nil ? "" : " part")
            + (region.map { " input [\($0.map(NSStringFromRect).joined(separator: "|"))]" } ?? "")
        let inside = view is MaterialView ? [] : view.subviews

        return ([line] + inside.map { tree(of: $0, pages: open, depth: depth + 1) }).joined(separator: "\n")
    }

    // As the window finds the view a press goes to, from its content's top left.
    private func pageAt(_ call: [JSONName: JSONValue]) throws -> JSONValue {
        let number = Self.number(call["window"])
        guard let content = NSApp.windows.first(where: { Double($0.windowNumber) == number })?.contentView else {
            throw Failure("no window \(call["window"] ?? .null)")
        }
        let x = Self.number(call["x"]) ?? 0
        let y = Self.number(call["y"]) ?? 0
        let local = CGPoint(x: x, y: content.isFlipped ? y : content.bounds.height - y)
        guard let hit = content.hitTest(content.superview.map { content.convert(local, to: $0) } ?? local) else {
            return .null
        }

        // The innermost page holding the view: a web page lies in the view of the page it is laid in.
        let open = pages()
        var view: NSView? = hit
        while let current = view {
            if let found = open.first(where: { $0.view === current }) { return found.id }
            view = current.superview
        }

        return .null
    }

    // The page the stage lays in `view` that is no web page: the shell's own, as a window's frame or buttons.
    private func partOf(_ view: NSView) -> (any StagePage)? {
        for case let .page(page, _, _, _, _, _) in stage.laid where page.view === view {
            return page
        }

        return nil
    }

    // Every mod's page by its mod's id, every surface it opened by `<mod>/<name>` and every native window's surface
    // view by its surface name.
    private func stagePages() -> [(id: JSONValue, page: any StagePage)] {
        let opened = modPages().flatMap { mod in
            [(JSONValue.string(mod.mod), mod as any StagePage)] + mod.surfaces.map { name, surface in
                (JSONValue.string("\(mod.mod)/\(name)"), surface as any StagePage)
            }
        }

        return opened + surfaceViews().map { name, view in (JSONValue.string(name), view as any StagePage) }
    }

    // A mod's page or a surface by its string id, a web page by its number id, as `pages` names them.
    private func stagePage(of page: JSONValue?) throws -> any StagePage {
        if let found = stagePages().first(where: { id, _ in id == page }) { return found.page }
        guard case .number? = page, let web = pages().first(where: { open in open.id == page }) else {
            throw Failure("no page \(page ?? .null)")
        }

        return WebStagePage(web.view)
    }

    private func capture(_ call: [JSONName: JSONValue]) async throws -> JSONValue {
        guard case let .array(given)? = call["layers"], case let .object(rect)? = call["rect"] else {
            throw Failure("a picture is of layers and a rect")
        }
        let layers = try given.map { layer in
            guard case let .object(fields) = layer, case let .object(frame)? = fields["frame"] else {
                throw Failure("a layer is a page or a material at a frame")
            }
            guard let material = Self.text(fields["material"]) else {
                return Stage.Layer.page(
                    try stagePage(of: fields["page"]),
                    rect: Self.rect(of: frame),
                    clip: Self.clip(of: fields["clips"])
                )
            }
            guard let glass = StageModel.Material(rawValue: material) else { throw Failure("no material \(material)") }

            return Stage.Layer.material(
                glass,
                rect: Self.rect(of: frame),
                cornerRadius: Self.number(fields["cornerRadius"]) ?? 0,
                opacity: Self.number(fields["opacity"]) ?? 1
            )
        }
        let png = try await desktop.stage.capture(
            layers,
            rect: Self.rect(of: rect),
            scale: Self.number(call["scale"]) ?? 1
        )

        return .string(png.base64EncodedString())
    }

    private func view(of page: JSONValue?) throws -> WKWebView {
        guard let found = pages().first(where: { open in open.id == page }) else {
            throw Failure("no page \(page ?? .null)")
        }

        return found.view
    }

    private func evaluate(_ expression: String, in view: WKWebView, world: WKContentWorld) async throws -> JSONValue {
        let text: String = try await withCheckedThrowingContinuation { continuation in
            view.callAsyncJavaScript(
                "return JSON.stringify(await (\n\(expression)\n)) ?? 'null'",
                arguments: [:],
                in: nil,
                in: world
            ) { result in
                continuation.resume(with: result.map { value in (value as? String) ?? "null" })
            }
        }

        return try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }

    private func key(_ call: [JSONName: JSONValue], into view: WKWebView?) throws {
        let window = try view.map(Self.window(of:)) ?? overlayKeyWindow() ?? hostWindow()
        let name = Self.text(call["code"]) ?? ""
        guard let code = KeyCode(name: name) else {
            throw Failure("no key code \(call["code"] ?? .null)")
        }
        let key = Self.text(call["key"]) ?? ""
        let characters = Self.characters[key] ?? key
        let flags = Self.flags(call["modifiers"])
        // A modifier's own key goes down and up as the keyboard sends it, a change of the modifiers.
        let own = Self.modifierKeys[name]
        if let view { web?.hand(view) ?? view.takeKeyboard() }
        let type = Self.text(call["type"])
        for down in type.map { [$0 == "down"] } ?? [true, false] {
            let type: NSEvent.EventType = own == nil ? (down ? .keyDown : .keyUp) : .flagsChanged
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: own.map { down ? flags.union($0) : flags.subtracting($0) } ?? flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: characters,
                charactersIgnoringModifiers: characters,
                isARepeat: false,
                keyCode: code.value
            ) else {
                throw Failure("no key event \(key)")
            }
            guard !input.took(event) else { continue }
            guard let view else {
                window.sendEvent(event)
                continue
            }
            switch type {
            case .keyDown: view.keyDown(with: event)
            case .keyUp: view.keyUp(with: event)
            default: view.flagsChanged(with: event)
            }
        }
    }

    // The machine's window of the overlay window that holds the local seat's keyboard, where a key of the machine's
    // goes, or nil.
    private func overlayKeyWindow() -> NSWindow? {
        guard let overlay = desktop.floatingNow().first(where: { $0.key }) else { return nil }

        return overlayWindow(overlay.id)
    }

    private func hostWindow() throws -> NSWindow {
        guard let host else { throw Failure("no host window") }
        return host
    }

    private func load(_ call: [JSONName: JSONValue]) throws {
        guard let url = Self.text(call["url"]).flatMap(URL.init(string:)) else {
            throw Failure("no address \(call["url"] ?? .null)")
        }
        let view = try view(of: call["page"])
        view.stopLoading()
        view.load(URLRequest(url: url))
    }

    private func drop(_ call: [JSONName: JSONValue]) async throws {
        guard case let .array(files)? = call["files"] else { throw Failure("a drop is { page, files, x, y }") }
        let paths = files.compactMap { Self.text($0) }
        let point = CGPoint(x: Self.number(call["x"]) ?? 0, y: Self.number(call["y"]) ?? 0)
        if let name = Self.text(call["page"]), let surface = surfaceViews()[name] {
            return surface.drop(paths, at: point)
        }
        try await view(of: call["page"]).sendDrop(paths.map { URL(fileURLWithPath: $0) }, at: point)
    }

    private func drag(_ call: [JSONName: JSONValue]) throws {
        guard let name = Self.text(call["page"]), let surface = surfaceViews()[name] else {
            throw Failure("no native window's surface \(call["page"] ?? .null)")
        }
        let point = Self.number(call["x"]).map { x in CGPoint(x: x, y: Self.number(call["y"]) ?? 0) }
        surface.drag(at: point)
    }

    private func menuRoles() -> [JSONValue] {
        let items = (NSApp.mainMenu?.items ?? []).flatMap { $0.submenu?.items ?? [] }
        return items.compactMap { item in
            item.action.flatMap { Self.roles[NSStringFromSelector($0)] }.map(JSONValue.string)
        }
    }

    private func mouse(_ call: [JSONName: JSONValue], into view: WKWebView) throws {
        let window = try Self.window(of: view)
        let event = try Self.mouseEvent(call, at: Self.point(call, in: view), in: window)
        guard !input.took(event) else { return }
        hand(event, to: view, in: window)
    }

    // `event` handed to `view` of `window`, a press pressing the window or panel that holds it where it is a page.
    private func hand(_ event: NSEvent, to view: NSView, in window: NSWindow) {
        let downs: [NSEvent.EventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if downs.contains(event.type) {
            if let page = view as? WKWebView {
                press(page, at: event)
                web?.hand(page) ?? page.takeKeyboard()
            } else {
                window.makeFirstResponder(view)
            }
        }
        switch event.type {
        case .leftMouseDown:
            view.mouseDown(with: event)

        case .rightMouseDown:
            view.rightMouseDown(with: event)

        case .otherMouseDown:
            view.otherMouseDown(with: event)

        case .leftMouseUp:
            view.mouseUp(with: event)

        case .rightMouseUp:
            view.rightMouseUp(with: event)

        case .otherMouseUp:
            view.otherMouseUp(with: event)

        case .leftMouseDragged:
            view.mouseDragged(with: event)

        case .rightMouseDragged:
            view.rightMouseDragged(with: event)

        case .otherMouseDragged:
            view.otherMouseDragged(with: event)

        default:
            view.mouseMoved(with: event)
        }
    }

    private func mouseAt(_ call: [JSONName: JSONValue]) throws {
        guard let host else { throw Failure("no host window") }
        let point = Point(x: Self.number(call["x"]) ?? 0, y: Self.number(call["y"]) ?? 0)
        let down = Self.text(call["type"]) == "down"
        let held = down ? nil : pressed.flatMap { $0.window == nil ? nil : $0 }
        let overlays = desktop.floatingRead().reversed()
        let overlay = held.map { view in overlays.first { overlayWindow($0.id) === view.window } }
            ?? overlays.first { $0.frame.contains(point) && overlayWindow($0.id) != nil }
        let window = held?.window ?? overlay.flatMap { overlayWindow($0.id) } ?? host
        guard let content = window.contentView else { throw Failure("no window content") }
        var local = call
        local["x"] = .number(point.x - (overlay?.frame.x ?? 0))
        local["y"] = .number(point.y - (overlay?.frame.y ?? 0))
        let location = Self.point(local, in: content)
        let event = try Self.mouseEvent(call, at: location, in: window)
        guard !input.took(event) else { return }
        let hit = content.hitTest(content.superview?.convert(location, from: nil) ?? location)
        if down { pressed = hit }
        if let view = held ?? hit { hand(event, to: view, in: window) }
    }

    // The machine's window of overlay window `id`, or nil.
    private func overlayWindow(_ id: Int) -> NSWindow? {
        desktop.pagesRead(id).lazy.compactMap { $0.page.view.window }.first
    }

    // A press in `view` by `event` is a press on the local seat's window that holds it, as a page's own press is. A
    // panel's is the input's own (Attach), as the machine's press is.
    private func press(_ view: WKWebView, at event: NSEvent) {
        let holds = { (id: Int) in self.desktop.pagesRead(id).contains { $0.page.view === view } }
        if let window = desktop.windowsRead(Desktop.local).first(where: { holds($0.id) }) {
            desktop.press(window.id)
        }
    }

    // `event` of the machine's input told as the Electron engine tells it: `{ event, type, page, key, buttons, x }`,
    // a key's page the one with the keyboard and the pointer's the one under it.
    private func tell(_ event: NSEvent) {
        switch event.type {
        case .keyDown, .keyUp:
            let characters = event.characters ?? ""
            let holder = event.window?.firstResponder as? NSView
            told?.append(.object([
                "event": .string("key"),
                "type": .string(event.type == .keyDown ? "down" : "up"),
                "page": holder.flatMap { holder in pages().first { $0.view === holder }?.id } ?? .null,
                "key": .string(Self.characters.first { $0.value == characters }?.key ?? characters)
            ]))

        case .flagsChanged, .scrollWheel:
            return

        default:
            let downs: [NSEvent.EventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            let ups: [NSEvent.EventType] = [.leftMouseUp, .rightMouseUp, .otherMouseUp]
            let frame = event.window?.contentView?.superview
            let hit = frame.flatMap { $0.hitTest($0.convert(event.locationInWindow, from: nil)) }
            let page = hit.flatMap { hit in pages().first { hit.isDescendant(of: $0.view) } }
            // A web button's bit in the system's pressed buttons: left 0, middle 2, right 1.
            let bits = [0, 2, 1]
            let button = bits[min(event.buttonNumber, 2)]
            var held = [0, 1, 2].filter { NSEvent.pressedMouseButtons & (1 << bits[$0]) != 0 }
            if ups.contains(event.type) { held.removeAll { $0 == button } }
            if event.type != .mouseMoved, !ups.contains(event.type), !held.contains(button) { held.append(button) }
            told?.append(.object([
                "event": .string("pointer"),
                "type": .string(downs.contains(event.type) ? "down" : ups.contains(event.type) ? "up" : "move"),
                "page": page?.id ?? .null,
                "buttons": .array(held.sorted().map { .number(Double($0)) }),
                "x": page.map { .number(Double($0.view.convert(event.locationInWindow, from: nil).x)) } ?? .null
            ]))
        }
    }

    private func snapshot(_ view: WKWebView) async throws -> JSONValue {
        let image = try await view.takeSnapshot(configuration: nil)
        guard let picture = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let png = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:]) else {
            throw Failure("the page drew nothing to take")
        }

        return .string(png.base64EncodedString())
    }

    private func snapshot(_ surface: SurfaceView) async throws -> JSONValue {
        if surface.isLayered {
            throw Failure("the surface is shown by a layer context, which only the window server draws: no snapshot")
        }
        guard let picture = await surface.picture(),
              let png = NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:]) else {
            throw Failure("the surface holds no frame to take")
        }

        return .string(png.base64EncodedString())
    }

    private func state(of view: WKWebView) -> JSONValue {
        let store = view.configuration.websiteDataStore.identifier?.uuidString.lowercased()
        return .object([
            "url": .string(view.url?.absoluteString ?? ""),
            "title": .string(view.title ?? ""),
            "loading": .bool(view.isLoading),
            "canGoBack": .bool(view.canGoBack),
            "canGoForward": .bool(view.canGoForward),
            "blank": .bool(view.backForwardList.currentItem == nil),
            "camera": .bool(view.cameraCaptureState == .active),
            "microphone": .bool(view.microphoneCaptureState == .active),
            "store": store.map(JSONValue.string) ?? .null
        ])
    }

    private func end(_ view: WKWebView) throws {
        let name = "_webProcessIdentifier"
        guard view.responds(to: NSSelectorFromString(name)), let process = view.value(forKey: name) as? Int32,
              process > 0 else {
            throw Failure("no web process")
        }

        kill(process, SIGKILL)
    }

    private func end(_ surface: SurfaceView) throws {
        guard let process = surface.drawer, process > 0 else { throw Failure("no process draws the surface") }
        kill(process, SIGKILL)
    }

    // The point `{ x, y }` of `call` from the top left of `view`, in its window's.
    private static func point(_ call: [JSONName: JSONValue], in view: NSView) -> CGPoint {
        let x = number(call["x"]) ?? 0
        let y = number(call["y"]) ?? 0

        return view.convert(CGPoint(x: x, y: view.isFlipped ? y : view.bounds.height - y), to: nil)
    }

    // The machine's mouse event of `call`'s `type`, `button` and `clicks` at `location` of `window`.
    private static func mouseEvent(
        _ call: [JSONName: JSONValue],
        at location: CGPoint,
        in window: NSWindow
    ) throws -> NSEvent {
        let button = Int(number(call["button"]) ?? 0)
        let types: [String: [NSEvent.EventType]] = [
            "down": [.leftMouseDown, .otherMouseDown, .rightMouseDown],
            "up": [.leftMouseUp, .otherMouseUp, .rightMouseUp],
            "dragged": [.leftMouseDragged, .otherMouseDragged, .rightMouseDragged],
            "moved": [.mouseMoved, .mouseMoved, .mouseMoved]
        ]
        guard let type = types[text(call["type"]) ?? ""]?[min(max(button, 0), 2)],
              let event = NSEvent.mouseEvent(
                with: type,
                location: location,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: Int(number(call["clicks"]) ?? 1),
                pressure: [.leftMouseUp, .otherMouseUp, .rightMouseUp, .mouseMoved].contains(type) ? 0 : 1
              ) else {
            throw Failure("no mouse event \(call["type"] ?? .null)")
        }

        return event
    }

    private static func window(of view: WKWebView) throws -> NSWindow {
        guard let window = view.window else { throw Failure("the page is in no window") }
        return window
    }

    private static func flags(_ value: JSONValue?) -> NSEvent.ModifierFlags {
        guard case let .array(names) = value else { return [] }
        return names.reduce(into: []) { flags, name in flags.formUnion(modifiers[text(name) ?? ""] ?? []) }
    }

    // A page's id as text: a mod's id, or a web page's number.
    private static func name(_ id: JSONValue) -> String {
        switch id {
        case let .string(text): text
        case let .number(number): String(Int(number))
        default: ""
        }
    }

    private static func address(_ page: (any StagePage)?) -> JSONValue {
        .string((page?.view as? WKWebView)?.url?.absoluteString ?? "")
    }

    private static func rect(_ rect: Rect) -> JSONValue {
        .object([
            "x": .number(rect.x), "y": .number(rect.y), "width": .number(rect.width), "height": .number(rect.height)
        ])
    }

    // The innermost of `clips`, each a rect with its `cornerRadius`, the one a layer's page is cut to; nil where none.
    private static func clip(of clips: JSONValue?) -> StageModel.Clip? {
        guard case let .array(all)? = clips, case let .object(fields)? = all.last else { return nil }
        return StageModel.Clip(rect: rect(of: fields), cornerRadius: number(fields["cornerRadius"]) ?? 0)
    }

    private static func rect(of fields: [JSONName: JSONValue]) -> Rect {
        Rect(
            x: number(fields["x"]) ?? 0,
            y: number(fields["y"]) ?? 0,
            width: number(fields["width"]) ?? 0,
            height: number(fields["height"]) ?? 0
        )
    }

    private static func text(_ value: JSONValue?) -> String? {
        guard case let .string(text) = value else { return nil }
        return text
    }

    private static func number(_ value: JSONValue?) -> Double? {
        guard case let .number(number) = value else { return nil }
        return number
    }
}
