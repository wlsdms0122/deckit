//
//  WebEngine.swift
//  DeckitWeb
//
//  Created by JSilver on 10/30/26.
//

import AppKit
import WebKit
import CNodeAPI

// The pages, windows and stages the module made, each by an id of its own, and what JavaScript does to them and to
// the pages' data stores (Export).
// - Pages: `make({ store, applicationName, cookieLifetime, scheme, clear, clearWhileBlank, fullSpeed, takesKeyboard,
//   scripts }, emit) -> id` (WebPage), `scripts` those its documents start with, as `run` takes them, set before
//   its view is made, `scheme` a scheme of its own (SchemeHandler), `clear` drawing nothing where the document
//   does not, as do the windows it opens, `clearWhileBlank` so until it commits its first page, `fullSpeed` running off
//   screen or covered as on it, `takesKeyboard` false having the keyboard only as it is given it or pressed, as do the
//   windows it opens; `load(id, url)`; `go(id, to)`; `focus(id)`;
//   `isFocused(id)`; `focusedPage()`, the page with the keyboard, or null; `state(id)`; `droppedFiles(id)`, the paths
//   of the files dropped on it last; `run(id, [{ source, world, mainFrameOnly }])`; `evaluate(id, source, world) ->
//   Promise of JSON`; `find(id, text, { backwards, caseSensitive }) -> Promise of whether it found it`;
//   `fetch(store, request, { limit, applicationName, cookieLifetime }) -> Promise of the answer` (WebRequest,
//   WebAnswer), sent as the store's pages made with `applicationName` send it, the session cookies it is set lasting
//   `cookieLifetime` as a page's do; `clear(store) -> Promise`; `close(id)`; `safariVersion()`.
// - Fonts: `fonts() -> { families, monospaced }`, the font families installed, by name, and those of them whose faces
//   are fixed-width.
// - Downloads a page started (WebDownload): `cancelDownload(id)`, nothing for one that ended.
// - Windows: `openWindow({ kind, size, title, showsTitle, color, material, buttons }, emit) -> id` (Window), `color`
//   `{ red, green, blue }` and `material` one of `hud`, `window`, `sidebar`, `menu`, `popover`;
//   `showWindow(id, { focus })`; `hideWindow(id)`; `closeWindow(id)`; `windowFrame(id)`, `setWindowFrame(id, rect)`,
//   in the screen's space; `windowState(id) -> { fullScreen, zoomed }`; `windowSize(id)`, `setWindowSize(id, size)`,
//   its content's; `setTitle(id, title)`; `setColor(id, color)`; `keyWindow()`, the window with the keyboard, or null;
//   `doubleClickTitleBar(id)`, as `actionOnDoubleClick()` says, what the person set a double click on a title bar to
//   do: `zoom`, `minimize` or `none`; `drag(id)`, moved by the press of the mouse under way, false where none is;
//   `previewFile(id, file, title)` and `closeFilePreview(id)`, Quick Look's panel over the window;
//   `showOpenDialog(id, options) -> Promise of the paths chosen, none when cancelled` and
//   `showSaveDialog(id, options) -> Promise of the path, or null`, as a sheet on it, `options` NSOpenPanel's (dress).
// - Input as a person's would come, through the app's watch on its events (WebPage+Input): `sendKey(id, { code, key,
//   alt, ctrl, meta, shift })`, `code` and `key` as the web names them; `sendMouse(id, { type, x, y })`, `type` `down`,
//   `dragged`, `up` or `moved`, at a point from the page's top left; `sendDrop(id, { files, x, y }) -> Promise`, files
//   from outside the app dropped there. `listenInput(emit)`, the machine's pointer and keyboard told as the app has
//   them to each listener, `emit('input', event)`, `{ event: 'pointer', type, x, y, button, buttons, modifiers,
//   count, dx, dy, page }` or `{ event: 'key', type, code, key, modifiers, repeat, page }` (Put), `page` the id of the
//   page it is delivered to and the point from that page's top left, or null and the point from the window's
//   content's; `putInput(id, event)`, such an event, `{ event: 'text', type, text }` or `{ event: 'clipboard', type:
//   'paste', text }`, put into a page for what its `source` names, the keyboard and the order of the views left as
//   they are. `snapshot(id) -> Promise of a PNG in base64`; `killProcess(id)`, its content's process ended as a crash
//   ends it; `pages()` and `windows()`, the ids of those open.
// - Stages (Stage): `makeStage() -> id`; `placeStage(id, { window, frame, front })`; `layStage(id, [{ page,
//   frame, clips, input, opacity, scale } | { page, hidden: true } | { material, frame, cornerRadius, opacity }])`,
//   `clips` the rects on the stage the page is cut to, each `{ x, y, width, height, cornerRadius }`, `input` the rects
//   in the page that take the pointer, all of it without, `opacity` how much of it or of a material shows, 1 without,
//   `scale` `{ by, x, y }` how it is drawn scaled, what is at p on the stage drawn at p * by + (x, y), its frame and
//   clips laid as given, and a material, the system's glass over what the window shows under its frame, or where the
//   system has none the material it names, named as a window's is; `showStage(id, on)`; `removeStage(id)`; and
//   `tree(window)`, a window's views as text, a page's view with its id and input region, a view that cuts what is in
//   it to rounded corners with their radius, a material with its number and without what is in it, a view drawn by a
//   layer transform marked scaled, a view drawn at less than all of it with its alpha, and the view with the window's
//   keyboard marked; `pageAt(window, { x, y }) -> id`,
//   the page a press at a point of the window's content, from its top left, reaches as the window hit tests it, or
//   null where it reaches none.
// - Pictures (Capture): `capture(layers, { rect, scale }) -> Promise of a PNG in base64`, `rect` of a stage as
//   `layers`, those `layStage` takes, would have it, made from what each page draws, a material drawn as a stand-in
//   for the screen's, what is under it blurred within its frame at its opacity, `scale` pixels a point, 1 without.
// A store is a UUID, as WebKit names a data store; none keeps nothing.
@MainActor
final class WebEngine {
    // MARK: - Property
    private let node: Node
    private var pages: [Int: WebPage] = [:]
    private var windows: [Int: Window] = [:]
    private var stages: [Int: Stage] = [:]
    private var downloads: [Int: WebDownload] = [:]
    // A data store is opened once and kept: the cookie store of one let go reads nothing, and keeps nothing it is
    // given, once no page holds the store.
    private var stores: [UUID: WKWebsiteDataStore] = [:]
    private var keepers: [UUID: CookieKeeper] = [:]
    private var lastID = 0
    private lazy var input = InputMonitor { [weak self] view in
        self?.page(holding: view)
    }

    // MARK: - Initializer
    init(node: Node) {
        self.node = node
    }

    // MARK: - Public
    func call(_ export: Export, _ arguments: [napi_value]) throws -> napi_value? {
        let argument = { (index: Int) throws -> napi_value in
            guard index < arguments.count, !self.node.isNothing(arguments[index]) else {
                throw NodeError(message: "\(export) needs argument \(index + 1)")
            }

            return arguments[index]
        }
        let page = { () throws -> WebPage in
            let id = try self.node.integer(try argument(0))
            guard let page = self.pages[id] else { throw NodeError(message: "no web page \(id)") }

            return page
        }
        let string = { (index: Int) throws -> String in try self.node.string(try argument(index)) }
        let window = { (index: Int) throws -> Window in
            let id = try self.node.integer(try argument(index))
            guard let window = self.windows[id] else { throw NodeError(message: "no window \(id)") }

            return window
        }
        let stage = { () throws -> Stage in
            let id = try self.node.integer(try argument(0))
            guard let stage = self.stages[id] else { throw NodeError(message: "no stage \(id)") }

            return stage
        }

        switch export {
        case .make:
            return try node.make(try make(try argument(0), emit: try argument(1)))

        case .load:
            let address = try string(1)
            guard let url = URL(string: address) else { throw NodeError(message: "not an address: \(address)") }
            try page().load(url)

        case .go:
            try page().go(try string(1))

        case .focus:
            try page().focus()

        case .isFocused:
            return try node.make(try page().isFocused)

        case .focusedPage:
            let responder = NSApp.keyWindow?.firstResponder as? NSView
            return try node.make(responder.flatMap { self.page(holding: $0) }?.id)

        case .state:
            return try node.make(try page().state)

        case .droppedFiles:
            return try node.make(try page().droppedFiles)

        case .run:
            try page().run(try UserScript.read(node, try argument(1)))

        case .evaluate:
            let world = arguments.count > 2 && !node.isNothing(arguments[2]) ? try string(2) : "page"
            let (promise, settle) = try promised()
            try page().evaluate(try string(1), in: UserScript.World(rawValue: world) ?? .page) { result in
                settle(result.map { $0 })
            }
            return promise

        case .find:
            let options = arguments.count > 2 && !node.isNothing(arguments[2]) ? arguments[2] : nil
            let flag = { (name: String) throws -> Bool in
                try options.flatMap { try self.node.member($0, name) }.map { try self.node.bool($0) } ?? false
            }
            let (promise, settle) = try promised()
            try page().find(try string(1), backwards: try flag("backwards"), caseSensitive: try flag("caseSensitive")) {
                settle(.success($0))
            }
            return promise

        case .fetch:
            let store = try storeOf(try string(0))
            let request = try WebRequest(try argument(1), in: node)
            let options = try argument(2)
            guard let limit = try node.member(options, "limit").map({ try node.integer($0) }) else {
                throw NodeError(message: "fetch takes { limit, applicationName, cookieLifetime }")
            }
            let applicationName = try node.member(options, "applicationName").map { try node.string($0) } ?? ""
            let lifetime = try node.member(options, "cookieLifetime").map { try node.number($0) }
            let fetcher = WebFetcher(
                store: dataStore(store, cookieLifetime: lifetime),
                applicationName: applicationName
            )
            let (promise, settle) = try promised()
            Task { @MainActor in
                do {
                    settle(.success(try await fetcher.answer(to: request, limit: limit).value))
                } catch {
                    settle(.failure(error))
                }
            }
            return promise

        case .clear:
            let store = try storeOf(try string(0))
            let (promise, settle) = try promised()
            dataStore(store).removeData(
                ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                modifiedSince: .distantPast
            ) {
                MainActor.assumeIsolated { settle(.success(nil)) }
            }
            return promise

        case .close:
            let closed = try page()
            closed.close()
            pages[closed.id] = nil

        case .cancelDownload:
            downloads[try node.integer(try argument(0))]?.cancel()

        case .safariVersion:
            let version = Bundle(path: "/Applications/Safari.app")?
                .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            return try node.make(version)

        case .fonts:
            return try node.make(fonts())

        case .openWindow:
            return try node.make(try openWindow(try argument(0), emit: try argument(1)))

        case .showWindow:
            let options = arguments.count > 1 && !node.isNothing(arguments[1]) ? arguments[1] : nil
            let focus = try options.flatMap { try node.member($0, "focus") }.map { try node.bool($0) }
            try window(0).show(focus: focus ?? true)

        case .hideWindow:
            try window(0).hide()

        case .closeWindow:
            try window(0).close()

        case .windowFrame:
            return try node.make(Self.plain(try window(0).frame))

        case .windowState:
            let shown = try window(0).window
            return try node.make([
                "fullScreen": shown.styleMask.contains(.fullScreen),
                "zoomed": shown.isZoomed
            ] as [String: Any?])

        case .setWindowFrame:
            try window(0).setFrame(try node.rect(try argument(1)))

        case .windowSize:
            let size = try window(0).contentSize
            return try node.make(["width": Double(size.width), "height": Double(size.height)] as [String: Any?])

        case .setWindowSize:
            try window(0).setContentSize(try size(try argument(1)))

        case .setTitle:
            try window(0).setTitle(try string(1))

        case .setColor:
            try window(0).setColor(try color(arguments.count > 1 ? arguments[1] : nil))

        case .keyWindow:
            return try node.make(windows.values.first { $0.window.isKeyWindow }?.id)

        case .actionOnDoubleClick:
            return try node.make(Window.actionOnDoubleClick.rawValue)

        case .doubleClickTitleBar:
            try window(0).doubleClickTitleBar()

        case .drag:
            let window = try window(0)
            guard let press = input.press, press.window === window.window, NSEvent.pressedMouseButtons & 1 != 0 else {
                return try node.make(false)
            }
            window.drag(from: press)
            return try node.make(true)

        case .sendKey:
            let options = try argument(1)
            let text = { (name: String) throws -> String? in
                try self.node.member(options, name).map { try self.node.string($0) }
            }
            let held = { (name: String) throws -> Bool in
                try self.node.member(options, name).map { try self.node.bool($0) } ?? false
            }
            guard let code = try text("code").flatMap(KeyCode.init(name:)) else {
                throw NodeError(message: "a key is named by its code")
            }
            var modifiers: NSEvent.ModifierFlags = []
            if try held("alt") { modifiers.insert(.option) }
            if try held("ctrl") { modifiers.insert(.control) }
            if try held("meta") { modifiers.insert(.command) }
            if try held("shift") { modifiers.insert(.shift) }
            try page().sendKey(code, key: try text("key") ?? "", modifiers: modifiers, through: input)

        case .sendMouse:
            let options = try argument(1)
            guard let name = try node.member(options, "type").map({ try node.string($0) }),
                let type = Self.mouseEvents[name],
                let x = try node.member(options, "x"),
                let y = try node.member(options, "y")
            else {
                throw NodeError(message: "a mouse event is { type, x, y }, its type down, dragged, up or moved")
            }
            try page().sendMouse(type, at: CGPoint(x: try node.number(x), y: try node.number(y)), through: input)

        case .sendDrop:
            let options = try argument(1)
            guard let files = try node.member(options, "files").map({ try node.array($0).map(node.string) }),
                let x = try node.member(options, "x"),
                let y = try node.member(options, "y")
            else {
                throw NodeError(message: "a drop is { files, x, y }, `files` their paths")
            }
            let page = try page()
            let point = CGPoint(x: try node.number(x), y: try node.number(y))
            let (promise, settle) = try promised()
            Task { @MainActor in
                do {
                    try await page.sendDrop(files.map { URL(fileURLWithPath: $0) }, at: point)
                    settle(.success(nil))
                } catch {
                    settle(.failure(error))
                }
            }
            return promise

        case .snapshot:
            let (promise, settle) = try promised()
            try page().snapshot { result in
                settle(result.map { $0.base64EncodedString() })
            }
            return promise

        case .killProcess:
            try page().killProcess()

        case .pages:
            return try node.make(pages.keys.sorted())

        case .windows:
            return try node.make(windows.keys.sorted())

        case .previewFile:
            try window(0).previewFile(URL(fileURLWithPath: try string(1)), title: try string(2))

        case .closeFilePreview:
            try window(0).closeFilePreview()

        case .showOpenDialog:
            let shown = try window(0)
            let panel = NSOpenPanel()
            let options = arguments.count > 1 && !node.isNothing(arguments[1]) ? arguments[1] : nil
            try dress(panel, options)
            let flag = { (name: String) throws -> Bool? in
                try options.flatMap { try self.node.member($0, name) }.map { try self.node.bool($0) }
            }
            panel.canChooseFiles = try flag("canChooseFiles") ?? true
            panel.canChooseDirectories = try flag("canChooseDirectories") ?? false
            panel.allowsMultipleSelection = try flag("allowsMultipleSelection") ?? false
            let (promise, settle) = try promised()
            Task { @MainActor in
                let response = await shown.runSheet(panel)
                settle(.success(response == .OK ? panel.urls.map(\.path) : []))
            }
            return promise

        case .showSaveDialog:
            let shown = try window(0)
            let panel = NSSavePanel()
            try dress(panel, arguments.count > 1 && !node.isNothing(arguments[1]) ? arguments[1] : nil)
            let (promise, settle) = try promised()
            Task { @MainActor in
                let response = await shown.runSheet(panel)
                settle(.success(response == .OK ? panel.url?.path : nil))
            }
            return promise

        case .makeStage:
            lastID += 1
            stages[lastID] = Stage(id: lastID)
            return try node.make(lastID)

        case .placeStage:
            let options = try argument(1)
            guard let id = try node.member(options, "window"), let frame = try node.member(options, "frame") else {
                throw NodeError(message: "a stage is placed in a window, at a frame")
            }
            try stage().place(
                in: try self.window(at: id),
                frame: try node.rect(frame),
                front: try node.member(options, "front").map { try node.bool($0) } ?? false
            )

        case .layStage:
            try stage().lay(try layers(try argument(1)))

        case .capture:
            let options = try argument(1)
            guard let rect = try node.member(options, "rect") else {
                throw NodeError(message: "a picture is of a rect")
            }
            let scale = try node.member(options, "scale").map { try node.number($0) } ?? 1
            let (promise, settle) = try promised()
            Capture.take(try layers(try argument(0)), rect: try node.rect(rect), scale: CGFloat(scale)) { result in
                settle(result.map { $0.base64EncodedString() })
            }
            return promise

        case .showStage:
            try stage().show(try node.bool(try argument(1)))

        case .removeStage:
            let removed = try stage()
            removed.remove()
            stages[removed.id] = nil

        case .tree:
            return try node.make(tree(of: try window(0).window.contentView ?? NSView()))

        case .pageAt:
            return try node.make(pageTaking(try point(try argument(1)), in: try window(0).window))

        case .listenInput:
            input.listeners.append(try Emitter(node: node, function: try argument(0)))
            input.start()

        case .putInput:
            let event = try argument(1)
            guard let source = try node.member(event, "source").map({ try node.string($0) }), !source.isEmpty else {
                throw NodeError(message: "an event is put with its source")
            }
            try page().put(try put(event), source: source, through: input)
        }

        return node.undefined()
    }

    // MARK: - Private
    private func make(_ options: napi_value, emit: napi_value) throws -> Int {
        let store = try node.member(options, "store").map { try storeOf(try node.string($0)) }
        let lifetime = try node.member(options, "cookieLifetime").map { try node.number($0) }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store.map { store in dataStore(store, cookieLifetime: lifetime) }
            ?? .nonPersistent()
        configuration.applicationNameForUserAgent = try node.member(options, "applicationName")
            .map { try node.string($0) } ?? ""
        let emitter = try Emitter(node: node, function: emit)
        if let scheme = try node.member(options, "scheme").map({ try node.string($0) }) {
            configuration.setURLSchemeHandler(SchemeHandler(emitter: emitter), forURLScheme: scheme)
        }
        let fullSpeed = try node.member(options, "fullSpeed").map { try node.bool($0) } ?? false
        if fullSpeed { Self.runOffScreen(configuration.preferences) }
        let clear = try node.member(options, "clear").map { try node.bool($0) } ?? false
        let clearWhileBlank = try node.member(options, "clearWhileBlank").map { try node.bool($0) } ?? false
        let takesKeyboard = try node.member(options, "takesKeyboard").map { try node.bool($0) } ?? true
        let scripts = try node.member(options, "scripts").map { try UserScript.read(node, $0) } ?? []

        return adopt(
            configuration,
            scripts,
            emitter,
            clear: clear,
            clearWhileBlank: clearWhileBlank,
            fullSpeed: fullSpeed,
            takesKeyboard: takesKeyboard
        ).id
    }

    // A download a page started, kept by its id until it ends.
    private func keep(_ download: WKDownload, _ emitter: Emitter) {
        lastID += 1
        let kept = WebDownload(id: lastID, download: download, emitter: emitter) { [weak self] ended in
            self?.downloads[ended.id] = nil
        }
        downloads[kept.id] = kept
        kept.announce()
    }

    // A page of the module's, on `configuration`: a new one, or WebKit's for a window a page opened, drawn and run as
    // the page that opened it is.
    private func adopt(
        _ configuration: WKWebViewConfiguration,
        _ scripts: [UserScript],
        _ emitter: Emitter,
        clear: Bool,
        clearWhileBlank: Bool,
        fullSpeed: Bool,
        takesKeyboard: Bool
    ) -> WebPage {
        lastID += 1
        let page = WebPage(
            id: lastID,
            configuration: configuration,
            scripts: scripts,
            emitter: emitter,
            adopt: { [weak self] configuration, scripts, emitter in
                guard let self else { fatalError("a web page outlived the module") }

                return adopt(
                    configuration,
                    scripts,
                    emitter,
                    clear: clear,
                    clearWhileBlank: clearWhileBlank,
                    fullSpeed: fullSpeed,
                    takesKeyboard: takesKeyboard
                )
            },
            keep: { [weak self] download, emitter in
                self?.keep(download, emitter)
            }
        )
        if clear || clearWhileBlank { Self.drawNoBackground(page.view) }
        if fullSpeed { Self.runWhileCovered(page.view) }
        page.view.clearWhileBlank = clearWhileBlank && !clear
        page.view.takesKeyboard = takesKeyboard
        pages[page.id] = page
        input.start()

        return page
    }

    private func openWindow(_ options: napi_value, emit: napi_value) throws -> Int {
        let member = { (name: String) throws -> napi_value? in try self.node.member(options, name) }
        let size = try member("size").map { try self.size($0) } ?? CGSize(width: 800, height: 600)
        let buttons = try member("buttons").map { try point($0) }
        lastID += 1
        let window = Window(
            id: lastID,
            kind: try member("kind").map { Window.Kind(rawValue: try node.string($0)) ?? .titled } ?? .titled,
            size: size,
            title: try member("title").map { try node.string($0) } ?? "",
            showsTitle: try member("showsTitle").map { try node.bool($0) } ?? true,
            color: try color(try member("color")),
            material: try member("material").map { Self.materials[try node.string($0)] ?? .hudWindow },
            buttons: buttons,
            emitter: try Emitter(node: node, function: emit)
        )
        windows[window.id] = window
        let id = window.id
        window.ended = { [weak self] in
            self?.windows[id] = nil
        }

        return id
    }

    // A dialog's `title`, `message`, `prompt`, `directory` it opens in, `name` in its name field, and whether it
    // `canCreateDirectories` and `showsHiddenFiles`, as `options` give them.
    private func dress(_ panel: NSSavePanel, _ options: napi_value?) throws {
        guard let options else { return }
        let text = { (name: String) throws -> String? in
            try self.node.member(options, name).map { try self.node.string($0) }
        }
        let flag = { (name: String) throws -> Bool? in
            try self.node.member(options, name).map { try self.node.bool($0) }
        }
        if let title = try text("title") { panel.title = title }
        if let message = try text("message") { panel.message = message }
        if let prompt = try text("prompt") { panel.prompt = prompt }
        if let directory = try text("directory") {
            panel.directoryURL = URL(fileURLWithPath: directory, isDirectory: true)
        }
        if let name = try text("name") { panel.nameFieldStringValue = name }
        if let create = try flag("canCreateDirectories") { panel.canCreateDirectories = create }
        if let hidden = try flag("showsHiddenFiles") { panel.showsHiddenFiles = hidden }
    }

    private func window(at value: napi_value) throws -> Window {
        let id = try node.integer(value)
        guard let window = windows[id] else { throw NodeError(message: "no window \(id)") }

        return window
    }

    private func size(_ value: napi_value) throws -> CGSize {
        guard let width = try node.member(value, "width"), let height = try node.member(value, "height") else {
            throw NodeError(message: "a size needs width and height")
        }

        return CGSize(width: try node.number(width), height: try node.number(height))
    }

    // An event as JavaScript puts one (Put).
    private func put(_ value: napi_value) throws -> Put {
        let text = { (name: String) throws -> String? in
            try self.node.member(value, name).map { try self.node.string($0) }
        }
        let number = { (name: String) throws -> Double? in
            try self.node.member(value, name).map { try self.node.number($0) }
        }
        var modifiers: NSEvent.ModifierFlags = []
        for name in try node.member(value, "modifiers").map({ try node.array($0).map(node.string) }) ?? [] {
            guard let flag = Put.modifiers.first(where: { $0.name == name })?.flag else {
                throw NodeError(message: "no modifier \(name)")
            }
            modifiers.insert(flag)
        }
        switch (try text("event"), try text("type")) {
        case let ("pointer", type?):
            guard let kind = Put.Pointer.Kind(rawValue: type), let x = try number("x"), let y = try number("y") else {
                throw NodeError(message: "a pointer event is { type, x, y }, its type move, down, up or scroll")
            }
            return .pointer(Put.Pointer(
                kind: kind,
                point: CGPoint(x: x, y: y),
                button: Int(try number("button") ?? 0),
                buttons: try node.member(value, "buttons").map { try node.array($0).map(node.integer) },
                modifiers: modifiers,
                count: Int(try number("count") ?? 1),
                delta: CGVector(dx: try number("dx") ?? 0, dy: try number("dy") ?? 0)
            ))

        case let ("key", type?) where type == "down" || type == "up":
            guard let code = try text("code").flatMap(KeyCode.init(name:)) else {
                throw NodeError(message: "a key is named by its code")
            }
            return .key(Put.Key(
                isDown: type == "down",
                code: code,
                key: try text("key") ?? "",
                modifiers: modifiers,
                isRepeat: try node.member(value, "repeat").map { try node.bool($0) } ?? false
            ))

        case ("text", "insert"):
            return .text(.insert(try text("text") ?? ""))

        case ("text", "compose"):
            return .text(.compose(try text("text") ?? ""))

        case ("text", "commit"):
            return .text(.commit)

        case ("text", "cancel"):
            return .text(.cancel)

        case ("clipboard", "paste"):
            return .paste(try text("text") ?? "")

        default:
            throw NodeError(message: "an event put is a pointer, a key, a text or a paste, of a type it has")
        }
    }

    // The layers JavaScript names, as `layStage` takes them.
    private func layers(_ value: napi_value) throws -> [Stage.Layer] {
        try node.array(value).map { layer in
            if let material = try node.member(layer, "material") {
                guard let frame = try node.member(layer, "frame") else {
                    throw NodeError(message: "a material is laid at a frame")
                }
                let opacity = try node.member(layer, "opacity").map { try node.number($0) } ?? 1
                return .material(
                    Self.materials[try node.string(material)] ?? .menu,
                    rect: try node.rect(frame),
                    cornerRadius: try node.member(layer, "cornerRadius").map { try node.number($0) } ?? 0,
                    opacity: CGFloat(min(1, max(0, opacity)))
                )
            }
            guard let id = try node.member(layer, "page") else { throw NodeError(message: "a layer needs a page") }
            let page = try node.integer(id)
            guard let laid = pages[page] else { throw NodeError(message: "no web page \(page)") }
            if try node.member(layer, "hidden").map({ try node.bool($0) }) == true {
                return .page(laid, frame: nil, clips: [], input: nil, opacity: 1, scale: nil)
            }
            guard let frame = try node.member(layer, "frame") else {
                throw NodeError(message: "a layer is { page, frame, clips, input } or { page, hidden: true }")
            }
            let clips = try node.member(layer, "clips").map { try node.array($0) } ?? []
            let opacity = try node.member(layer, "opacity").map { try node.number($0) } ?? 1
            let scale = try node.member(layer, "scale").map { scale in
                Stage.Scale(
                    by: CGFloat(max(0.001, try node.member(scale, "by").map { try node.number($0) } ?? 1)),
                    x: CGFloat(try node.member(scale, "x").map { try node.number($0) } ?? 0),
                    y: CGFloat(try node.member(scale, "y").map { try node.number($0) } ?? 0)
                )
            }

            return .page(
                laid,
                frame: try node.rect(frame),
                clips: try clips.map { clip in
                    Stage.Clip(
                        rect: try node.rect(clip),
                        cornerRadius: try node.member(clip, "cornerRadius").map { try node.number($0) } ?? 0
                    )
                },
                input: try node.member(layer, "input").map { try node.array($0).map { try node.rect($0) } },
                opacity: CGFloat(min(1, max(0, opacity))),
                scale: scale
            )
        }
    }

    private func point(_ value: napi_value) throws -> CGPoint {
        guard let x = try node.member(value, "x"), let y = try node.member(value, "y") else {
            throw NodeError(message: "a point needs x and y")
        }

        return CGPoint(x: try node.number(x), y: try node.number(y))
    }

    // `{ red, green, blue }`, each 0 to 255, or none.
    private func color(_ value: napi_value?) throws -> NSColor? {
        guard let value, !node.isNothing(value) else { return nil }
        let part = { (name: String) throws -> CGFloat in
            guard let part = try self.node.member(value, name) else {
                throw NodeError(message: "a colour needs \(name)")
            }

            return CGFloat(try self.node.number(part)) / 255
        }

        return NSColor(srgbRed: try part("red"), green: try part("green"), blue: try part("blue"), alpha: 1)
    }

    private static let mouseEvents: [String: NSEvent.EventType] = [
        "down": .leftMouseDown,
        "dragged": .leftMouseDragged,
        "up": .leftMouseUp,
        "moved": .mouseMoved
    ]

    private static let materials: [String: NSVisualEffectView.Material] = [
        "hud": .hudWindow,
        "window": .underWindowBackground,
        "sidebar": .sidebar,
        "menu": .menu,
        "popover": .popover
    ]

    private static func plain(_ rect: CGRect) -> [String: Any?] {
        ["x": Double(rect.minX), "y": Double(rect.minY), "width": Double(rect.width), "height": Double(rect.height)]
    }

    // WebKit's settings that keep a page's timers and process at full speed while it is not seen, where it has them.
    private static func runOffScreen(_ preferences: WKPreferences) {
        preferences.inactiveSchedulingPolicy = .none
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        for name in ["_setHiddenPageDOMTimerThrottlingEnabled:", "_setPageVisibilityBasedProcessSuppressionEnabled:"] {
            let selector = NSSelectorFromString(name)
            guard preferences.responds(to: selector) else { continue }
            unsafeBitCast(preferences.method(for: selector), to: Setter.self)(preferences, selector, false)
        }
    }

    // WebKit's setting that keeps a page seen, its animation frames running, while other windows cover its window,
    // where it has it.
    private static func runWhileCovered(_ view: WKWebView) {
        let selector = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")
        guard view.responds(to: selector) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(view.method(for: selector), to: Setter.self)(view, selector, false)
    }

    // Clear where the document draws nothing, where WebKit lets a page be.
    private static func drawNoBackground(_ view: WKWebView) {
        guard view.responds(to: NSSelectorFromString("_setDrawsBackground:")) else { return }
        view.setValue(false, forKey: "drawsBackground")
    }

    private func fonts() -> [String: Any?] {
        let manager = NSFontManager.shared
        let monospaced = Set(
            (manager.availableFontNames(with: .fixedPitchFontMask) ?? []).compactMap { name in
                NSFont(name: name, size: 0)?.familyName
            }
        )
        let families = manager.availableFontFamilies

        return ["families": families, "monospaced": families.filter(monospaced.contains)]
    }

    // The store of `id`, opened the first time: a web view is made with it then, since its cookie store may read none
    // of the cookies kept on disk until one has. With `cookieLifetime`, the session cookies its sites set last that
    // long (CookieKeeper).
    private func dataStore(_ id: UUID, cookieLifetime: TimeInterval? = nil) -> WKWebsiteDataStore {
        let opened = stores[id] ?? {
            let opened = WKWebsiteDataStore(forIdentifier: id)
            let configuration = WKWebViewConfiguration()
            configuration.websiteDataStore = opened
            _ = WKWebView(frame: .zero, configuration: configuration)
            stores[id] = opened
            return opened
        }()
        if let cookieLifetime, keepers[id] == nil {
            keepers[id] = CookieKeeper(store: opened.httpCookieStore, lifetime: cookieLifetime)
        }

        return opened
    }

    private func storeOf(_ text: String) throws -> UUID {
        guard let store = UUID(uuidString: text) else { throw NodeError(message: "not a data store: \(text)") }

        return store
    }

    private func page(holding view: NSView) -> WebPage? {
        pages.values.first { view.isDescendant(of: $0.view) }
    }

    // A promise, and what settles it with a value or an error, as a callback settles one, so what waits on it runs
    // then.
    private func promised() throws -> (napi_value?, @MainActor (Result<Any?, Error>) -> Void) {
        var deferred: napi_deferred?
        var promise: napi_value?
        try node.check(napi_create_promise(node.environment, &deferred, &promise))
        let node = node
        let settle: @MainActor (Result<Any?, Error>) -> Void = { result in
            var handles: napi_handle_scope?
            napi_open_handle_scope(node.environment, &handles)
            defer { napi_close_handle_scope(node.environment, handles) }
            var resource: napi_value?
            var name: napi_value?
            var context: napi_async_context?
            var scope: napi_callback_scope?
            napi_create_object(node.environment, &resource)
            napi_create_string_utf8(node.environment, "deckit-web", 10, &name)
            napi_async_init(node.environment, resource, name, &context)
            napi_open_callback_scope(node.environment, resource, context, &scope)
            switch result {
            case let .success(value):
                napi_resolve_deferred(node.environment, deferred, (try? node.make(value)) ?? node.undefined())

            case let .failure(error):
                var message: napi_value?
                var thrown: napi_value?
                let text = (error as? NodeError)?.message ?? error.localizedDescription
                napi_create_string_utf8(node.environment, text, text.utf8.count, &message)
                napi_create_error(node.environment, nil, message, &thrown)
                napi_reject_deferred(node.environment, deferred, thrown)
            }
            napi_close_callback_scope(node.environment, scope)
            napi_async_destroy(node.environment, context)
        }

        return (promise, settle)
    }

    // The page whose view a press at `point` of `window`'s content, from its top left, reaches, through the views laid
    // there, their clips and their input regions, as the window finds the view a press goes to.
    private func pageTaking(_ point: CGPoint, in window: NSWindow) -> Int? {
        guard let content = window.contentView else { return nil }
        let local = CGPoint(x: point.x, y: content.isFlipped ? point.y : content.bounds.height - point.y)
        guard let hit = content.hitTest(content.superview.map { content.convert(local, to: $0) } ?? local) else {
            return nil
        }

        return pages.first { hit.isDescendant(of: $0.value.view) }?.key
    }

    private func tree(of view: NSView, depth: Int = 0) -> String {
        let cut = view.layer.flatMap { $0.masksToBounds && $0.cornerRadius > 0 ? $0.cornerRadius : nil }
        let radius = cut.map { " radius \($0)" } ?? ""
        let line = String(repeating: "  ", count: depth)
            + "\(type(of: view)) \(NSStringFromRect(view.frame))\(view.isHidden ? " hidden" : "")"
            + "\(view.isFlipped ? " flipped" : "")"
            + "\(view.window?.firstResponder === view ? " responder" : "")"
            + radius
            + (view.layer.map { CATransform3DIsIdentity($0.transform) ? "" : " scaled" } ?? "")
            + (((view as? MaterialView)?.material ?? (view as? NSVisualEffectView)?.material).map {
                " material \($0.rawValue)"
            } ?? "")
            + (view.alphaValue < 1 ? " alpha \(view.alphaValue)" : "")
            + (pages.values.first { $0.view === view }.map { " page \($0.id)" } ?? "")
            + ((view as? WebPageView)?.inputRegion.map { " input [\($0.map(NSStringFromRect).joined(separator: "|"))]" }
                ?? "")

        let inside = view is MaterialView ? [] : view.subviews

        return ([line] + inside.map { tree(of: $0, depth: depth + 1) }).joined(separator: "\n")
    }
}
