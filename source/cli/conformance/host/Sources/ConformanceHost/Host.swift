//
//  Host.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import AppKit
import WebKit
import Deck
import Deckit
import DeckitWire
import DeckitSystem
import DeckitWeb
import DeckitShell

// The conformance runner's host app: deckit connected over the recording machine, set up as the case's [host] says,
// with the host's layer stacked over it on each mod's page (conformance/page.js), on the base system, on the base web
// over the web engine, or on the base shell over the shell over the web engine. On the base web it shows a mod's page
// in a window of its own once its layer shows a web page there, and a web page shown apart in another, and presses a
// web page its layer showed with WebKit's input, as a person's press comes. On the base shell it hands the shell the
// look the case names, and turns it as asked, and the shell shows a web page apart on the desktop. It reaches deckit
// only through what connect answers, and talks to the runner over its socket: it says once whether the start settled
// or was refused, answers each input and look it is asked, an input once no run is between two states, and quits
// when asked.
@MainActor
final class Host {
    // MARK: - Property
    private static let call = layerChannel("conformance/call")
    private static let heard = layerChannel("conformance/heard")
    private static let delegated = layerChannel("conformance/delegated")
    private static let show = layerChannel("conformance/show")
    private static let quiet = layerChannel("conformance/quiet")
    // Where a press in a web page lands, from its top left.
    private static let pressed = NSPoint(x: 10, y: 10)
    // How far below a frame's top the hand presses its title bar.
    private static let barMiddle = 24.0

    private let setup: Setup
    private let folder: URL
    private var socket: RunnerSocket?
    private var machine: RecordingMachine?
    private var deckit: Connected?
    private var shell: Attach?
    // The window the desktop fills on the base shell, the machine's screen's size, off every screen and never shown.
    private var desktopWindow: HostWindow?
    private var desktopView: NSView? // the stage's view, which fills that window
    private var desktopStage: RestingStage? // the stage the desktop lays, which tells when it rests
    private var settled = false
    private var windows: [ObjectIdentifier: NSWindow] = [:] // each view shown in a window of the host's, by its owner
    private var showed: [Double: WKWebView] = [:] // a show's place -> the web page it showed

    // MARK: - Initializer
    // `folder` is the host app's: the deckit archive unpacked as deckit/, and the scripts each page starts with.
    init(setup: Setup, folder: URL) {
        self.setup = setup
        self.folder = folder
    }

    // MARK: - Public
    func start() {
        let socket = RunnerSocket(
            port: setup.port,
            heard: { [weak self] message in self?.heard(message) },
            closed: { exit(0) }
        )
        self.socket = socket
        socket.start()
        do {
            let deckit = try connect()
            self.deckit = deckit
            Task {
                do {
                    try await deckit.whenStarted()
                    if let shell, let web = try await deckit.web() { shell.bind(web) }
                    await runsSettled()
                    settle(.object([:]))
                } catch {
                    refused(error)
                }
            }
        } catch {
            refused(error)
        }
    }

    // MARK: - Private
    private static func layerChannel(_ name: String) -> Channel {
        Channel(name: name, to: .page, fields: [], reply: true, sync: false, guard: nil)
    }

    // Deckit connected as the case's [host] says, everything it is handed before the start part of starting it.
    private func connect() throws -> Connected {
        guard ["system", "web", "shell"].contains(setup.base) else {
            throw CallError("this host runs the bases system, web and shell, not \(setup.base)")
        }
        let shell = setup.base == "shell"
        let library = folder.appending(path: "deckit")
        let described = try JSONDecoder().decode(
            [String: JSONValue].self,
            from: Data(contentsOf: library.appending(path: "deckit.json"))
        )
        let version = described["version"].flatMap(Self.text) ?? ""
        guard let api = Version(setup.api) else { throw CallError("\(setup.api) is no version") }
        let script = try String(contentsOf: folder.appending(path: setup.preload), encoding: .utf8)
        let reader = try String(contentsOf: folder.appending(path: setup.reader), encoding: .utf8)
        let machine = RecordingMachine(app: (name: "Deckit conformance", version: version), setup: setup)
        self.machine = machine
        let key = try runKey()
        let stage = shell ? makeDesktopStage() : nil
        let dialogs = PageDialogs()
        let attach = stage.map { stage in
            Attach(folders: machine, reveal: machine, floating: machine, keys: machine, stage: stage)
        }

        let deckit = Connected.connect(
            machine: Connected.Machine(
                clipboard: machine,
                notifications: machine,
                opening: machine,
                app: machine,
                sitting: machine,
                transport: SocketTransport(),
                dialogs: dialogs,
                keeping: machine,
                reaching: machine,
                maker: PageMaking(
                    storage: ModStorage(key: key, id: setup.id),
                    script: script,
                    reader: reader,
                    dialogs: dialogs
                )
            ),
            config: Connected.Config(
                id: setup.id,
                name: "Deckit conformance",
                api: api,
                key: key,
                version: version,
                source: described["source"].flatMap(Self.text) ?? ""
            ),
            folders: Connected.Folders(
                home: URL(filePath: setup.home, directoryHint: .isDirectory),
                ship: setup.ship,
                sources: setup.sources.map { source in URL(filePath: source, directoryHint: .isDirectory) },
                downloads: URL(filePath: setup.downloads, directoryHint: .isDirectory)
            ),
            web: setup.base != "system",
            mainProcess: setup.mainProcess,
            layers: (attach.map { [$0.layer] } ?? []) + [Layer(name: "conformance")],
            permissions: (shell ? Attach.permissions : []) + setup.permissions,
            fields: (shell ? Attach.fields : []) + setup.fields
        )
        if let attach {
            try attach.bind(deckit.channels)
            try attach.serve(deckit)
            attach.desktop.bar = setup.bar ?? 0
            attach.input.start()
            attach.onTitled = { [weak self] title in self?.desktopWindow?.title = title }
            self.shell = attach
        }

        return deckit
    }

    // A stage that fills the desktop's window, 1280 by 800, off every screen, in front and never key, so that the
    // pages laid in it draw and run their animation frames.
    private func makeDesktopStage() -> RestingStage {
        let window = HostWindow(
            kind: .titled,
            size: CGSize(width: 1280, height: 800),
            title: "Deckit conformance",
            activates: false
        )
        window.frame = CGRect(origin: CGPoint(x: -40000, y: -38000), size: window.frame.size)
        window.window.orderFrontRegardless()
        desktopWindow = window
        let stage = Stage()
        stage.place(in: window)
        desktopView = stage.view
        let resting = RestingStage(stage)
        desktopStage = resting

        return resting
    }

    // The run's data key, kept in the host app's own folder of data from the run's first start: every data store is
    // named under it, so a run sees no other run's web data.
    private func runKey() throws -> String {
        let file = URL(filePath: setup.electron, directoryHint: .isDirectory).appending(path: "key")
        if let kept = try? String(contentsOf: file, encoding: .utf8) { return kept }
        let key = UUID().uuidString
        try key.write(to: file, atomically: true, encoding: .utf8)

        return key
    }

    private func settle(_ came: JSONValue) {
        guard !settled else { return }
        settled = true
        socket?.say(.object(["settled": came]))
    }

    private func refused(_ error: any Error) {
        let refusal = CallError(error)
        settle(.object([
            "refuses": .string("call"),
            "kind": refusal.kind.map(JSONValue.string) ?? .null,
            "message": .string(refusal.message)
        ]))
    }

    // A quit ends every run first; any other message is answered under its id, after an input once no run is between
    // two states, a run a page starts or ends as it takes what it was told too.
    private func heard(_ asked: JSONValue) {
        let members = Self.members(asked)
        if members["quit"] == .bool(true) {
            Task {
                await deckit?.quit()
                exit(0)
            }
            return
        }
        Task {
            let came = await answer(members)
            if members["input"] != nil {
                await runsSettled()
                await told()
                while await runsSettled() { await told() }
            }
            socket?.say(.object(["id": members["id"] ?? .null, "came": came]))
        }
    }

    private func answer(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        await told()
        if let input = asked["input"].flatMap(Self.text) {
            switch input {
            case "call":
                return await request(asked)

            case "show":
                return await show(asked)

            case "activate":
                return await activate(asked)

            case "press":
                return press(asked["notification"].flatMap(Self.number) ?? 0)

            case "parties":
                return await partiesSettled(asked["attached"])

            // The ask to sit handed last that no party names is the party's, as the runner tells.
            case "asked":
                machine?.name(asked["party"].flatMap(Self.text) ?? "")
                return .object([:])

            case "answer":
                let party = asked["party"].flatMap(Self.text) ?? ""
                guard machine?.answer(party, allow: asked["allow"] == .bool(true)) == true else {
                    return none("the host holds no ask of \(party)")
                }
                return .object([:])

            case "window" where shell != nil:
                return await hand(asked)

            case "desktop" where shell != nil:
                return scroll(asked)

            case "drop" where shell != nil:
                return await drop(asked)

            case "key" where shell != nil:
                return key(Self.members(asked["keystroke"] ?? .null), outside: asked["outside"] == .bool(true))

            case "appearance" where shell != nil:
                machine?.turn(dark: asked["appearance"] == .string("dark"))
                return .object([:])

            default:
                return none("this host answers no input \(input) on the base \(setup.base)")
            }
        }
        return await look(asked)
    }

    // What a call comes to: what the request the mod's run makes answers, `{ refuses, kind, message }` for its refusal,
    // or `{ none }` where no run of the mod is running or its handle has no such member.
    private func request(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        let (page, none) = await runningPage(of: asked["mod"].flatMap(Self.text) ?? "")
        guard let deckit, let page else { return none }
        let names: [JSONName] = ["member", "args", "step", "handle", "of", "listener", "handed", "delegated"]
        let payload = asked.filter { name, _ in names.contains(name) }
        do {
            return try await deckit.channels.ask(page, on: Self.call, .object(payload))
        } catch {
            let refusal = CallError(error)
            return .object([
                "refuses": refusal.stage.map(JSONValue.string) ?? .null,
                "kind": refusal.kind.map(JSONValue.string) ?? .null,
                "message": .string(refusal.message)
            ])
        }
    }

    // What a show comes to: what the mod's run's layer answers as it shows the web page the case names, kept by the
    // step's place, with the mod's page in a window of the host's.
    private func show(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        let (running, none) = await runningPage(of: asked["mod"].flatMap(Self.text) ?? "")
        guard let deckit, let running else { return none }
        guard let page = running as? ModPage else { return self.none("the page of the run shows no web pages") }
        showInWindow(page.view, of: ObjectIdentifier(page))
        let web = try? await deckit.web()
        let before = web?.shown(by: page) ?? []
        let came: JSONValue
        do {
            let payload = asked.filter { name, _ in !["input", "mod", "id"].contains(name) }
            came = try await deckit.channels.ask(page, on: Self.show, .object(payload))
        } catch {
            let refusal = CallError(error)
            return .object([
                "refuses": refusal.stage.map(JSONValue.string) ?? .null,
                "kind": refusal.kind.map(JSONValue.string) ?? .null,
                "message": .string(refusal.message)
            ])
        }
        let made = (web?.shown(by: page) ?? []).subtracting(before).compactMap { id in web?.view(of: id) }.first
        if let made, let step = asked["step"].flatMap(Self.number) {
            if made.superview == nil { showInWindow(made, of: ObjectIdentifier(made)) }
            Self.seen(made)
            showed[step] = made
        }

        return came
    }

    // What an activate comes to: the web page the show at the place `of` showed pressed with the mouse's button, down
    // and up, inside it, `{}` once the pages the layer shows are quiet, or `{ none }` where it is not there.
    private func activate(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        let (page, none) = await runningPage(of: asked["mod"].flatMap(Self.text) ?? "")
        guard let deckit, let page else { return none }
        let of = asked["of"].flatMap(Self.number) ?? 0
        guard let view = showed[of], view.superview != nil, let window = view.window else {
            return self.none("step \(Int(of)) showed no web page that is there")
        }
        let at = view.convert(Self.pressed, to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: at,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ) else {
                return self.none("the page took no press")
            }
            if type == .leftMouseDown { view.mouseDown(with: event) } else { view.mouseUp(with: event) }
        }

        return (try? await deckit.channels.ask(page, on: Self.quiet, .object([:])))
            ?? self.none("the layer did not answer quiet")
    }

    // A view, a mod's page on the base web or a web page it shows apart, shown in a borderless window of the host's off
    // every screen, never key, filled by it, so that it draws and takes input, as do the web pages laid over a mod's
    // page: once for each `owner`.
    private func showInWindow(_ view: NSView, of owner: ObjectIdentifier) {
        guard setup.base == "web", windows[owner] == nil else { return }
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 800, height: 600),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        Self.seen(view)
        if let content = window.contentView {
            view.frame = content.bounds
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        window.orderFrontRegardless()
        windows[owner] = window
    }

    // What a person's hand on a window comes to: `{}`, or `{ none }` where the mod has no window of the name on the
    // desktop. On the newest one not minimized, a press in it, a click of its button `action` (`close`, `minimize`,
    // `zoom`), a drag of its title bar by `by` (dragBar), a drag of its edge `edge` by `by`, or a double click on its
    // title bar, each once what the desktop lays rests, as the hand finds the window where it is drawn. On a panel
    // window, a press alone, which leaves the key window key. On an overlay window, a press, or a drag by `by`.
    private func hand(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        guard let desktop = shell?.desktop else { return none("the shell has not started") }
        let mod = asked["mod"].flatMap(Self.text) ?? ""
        let name = asked["name"].flatMap(Self.text)
        let action = asked["action"].flatMap(Self.text) ?? ""
        let by = asked["by"].map(Self.members) ?? [:]
        let moved = Point(x: by["x"].flatMap(Self.number) ?? 0, y: by["y"].flatMap(Self.number) ?? 0)
        if let panel = desktop.panelsNow().first(where: { seen in seen.mod == mod && seen.name == name }) {
            guard action == "press" else { return none("a panel window has no \(action) a hand gives") }
            desktop.pressPanel(panel.id)
            return .object([:])
        }
        let normal = desktop.windowsNow().last { seen in seen.mod == mod && seen.name == name && !seen.minimized }
        if let window = normal {
            await desktopStage?.atRest()
            switch action {
            case "press": desktop.press(window.id)
            case "move": return await dragBar(window.frame, by: moved)
            case "doubleClick": desktop.doubleClick(window.id)
            case "resize":
                guard let edge = asked["edge"].flatMap(Self.text).flatMap(Layout.Edge.init) else {
                    return none("a resize needs an edge")
                }
                desktop.resize(window.id, edge: edge, by: moved)
            default:
                guard let button = Layout.Button(rawValue: action) else { return none("no hand gives \(action)") }
                desktop.click(window.id, button)
            }
            return .object([:])
        }
        guard let over = desktop.floatingNow().first(where: { seen in seen.mod == mod && seen.name == name }) else {
            return none("\(mod) has no window \(name ?? "") on screen")
        }
        switch action {
        case "press": desktop.press(over.id)
        case "move": desktop.move(over.id, by: moved)
        default: return none("an overlay window has no \(action) a hand gives")
        }
        return .object([:])
    }

    // What a drop comes to: the files at `paths` dragged in from outside the app and dropped at `at`, from the top left
    // of the newest window of `mod` named `name` not minimized, once what the desktop lays rests, on the page laid
    // there that takes the pointer, through WebKit, as the machine drops them; `{}`, or `{ none }` where the mod has
    // no such window or no page takes the drop there.
    private func drop(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        guard let desktop = shell?.desktop, let stage = desktopView, let resting = desktopStage else {
            return none("the desktop is not laid")
        }
        let (mod, name) = (asked["mod"].flatMap(Self.text) ?? "", asked["name"].flatMap(Self.text) ?? "")
        guard let window = desktop.windowsNow().last(where: { seen in
            seen.mod == mod && seen.name == name && !seen.minimized
        }) else { return none("\(mod) has no window \(name) on screen") }
        let at = asked["at"].map(Self.members) ?? [:]
        let frame = window.frame
        let (x, y) = (at["x"].flatMap(Self.number) ?? 0, at["y"].flatMap(Self.number) ?? 0)
        let point = Point(x: frame.x + x, y: frame.y + y)
        guard frame.contains(point) else { return none("the point is not in the window \(name)") }
        await resting.atRest()
        let hit = stage.hitTest(stage.convert(NSPoint(x: point.x, y: point.y), to: stage.superview))
        guard let hit, let laid = resting.pages.last(where: { laid in hit.isDescendant(of: laid.page.view) }) else {
            return none("no page takes the pointer there")
        }
        guard case let .array(each) = asked["paths"] ?? .null else { return none("a drop needs its paths") }
        let paths = each.compactMap(Self.text)
        let inside = CGPoint(x: point.x - laid.rect.x, y: point.y - laid.rect.y)
        do {
            switch laid.page {
            case let page as ModPage:
                try await page.drop(paths, at: inside)

            case let page as SurfacePage:
                try await page.drop(paths, at: inside)

            default:
                return none("the page laid there takes no drop")
            }
        } catch {
            return none("the page took no drop: \(error)")
        }
        return .object([:])
    }

    // A person's drag of the title bar of a window at `frame` by `by`: the mouse's button pressed on the bar's middle,
    // Self.barMiddle below the frame's top, dragged by `by` and let go there, each given alone to the view on the
    // desktop the press hit, the next once the mods' pages took what came of it; `{}`, or `{ none }` where no view
    // takes the pointer there.
    private func dragBar(_ frame: Rect, by: Point) async -> JSONValue {
        guard let stage = desktopView, let window = stage.window else { return none("the desktop is not laid") }
        let from = NSPoint(x: (frame.x + frame.width / 2).rounded(), y: frame.y + Self.barMiddle)
        let to = NSPoint(x: from.x + by.x, y: from.y + by.y)
        guard let view = stage.hitTest(stage.convert(from, to: stage.superview)) else {
            return none("no view takes the pointer on the title bar")
        }
        let steps: [(NSEvent.EventType, NSPoint)] = [(.leftMouseDown, from), (.leftMouseDragged, to)]
        for (type, at) in steps + [(.leftMouseUp, to)] {
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: stage.convert(at, to: nil),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseUp ? 0 : 1
            ) else {
                return none("the title bar took no drag")
            }
            switch type {
            case .leftMouseDown: view.mouseDown(with: event)
            case .leftMouseDragged: view.mouseDragged(with: event)
            default: view.mouseUp(with: event)
            }
            await told()
        }
        return .object([:])
    }

    // A key the person presses on the desktop's window, or on the overlay window with the keyboard,
    // `{ code, meta, control, alt, shift }`, down and up, as the app gets it: what the shell's input does not take goes
    // to the window's keyboard. Pressed `outside`, in another app in
    // front: the chord the machine gave the host app, if it gave it.
    private func key(_ keystroke: [JSONName: JSONValue], outside: Bool) -> JSONValue {
        if outside {
            Chord.keystrokeOf(.object(keystroke)).map { keystroke in machine?.pressOutside(keystroke) }
            return .object([:])
        }
        let name = keystroke["code"].flatMap(Self.text) ?? ""
        let over = shell?.desktop.floatingNow().first { seen in seen.key }.flatMap { seen in
            machine?.keyboard(seen.id)
        }
        guard let window = over ?? desktopWindow?.window, let input = shell?.input, let code = KeyCode(name: name)
        else {
            return none("no key \(name) to press")
        }
        let flags: [(JSONName, NSEvent.ModifierFlags)] = [
            ("meta", .command), ("control", .control), ("alt", .option), ("shift", .shift)
        ]
        let held = flags.filter { name, _ in keystroke[name] == .bool(true) }.map { _, flag in flag }
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(held),
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                characters: "",
                charactersIgnoringModifiers: "",
                isARepeat: false,
                keyCode: code.value
            ) else {
                return none("the window took no key")
            }
            if !input.took(event) { window.sendEvent(event) }
        }

        return .object([:])
    }

    // What a scroll on the desktop at `at` comes to: `{}` where no window lies, which moves nothing, or `{ none }`
    // where a window takes it, since this host gives no page a scroll.
    private func scroll(_ asked: [JSONName: JSONValue]) -> JSONValue {
        let at = asked["at"].map(Self.members) ?? [:]
        let point = Point(x: at["x"].flatMap(Self.number) ?? 0, y: at["y"].flatMap(Self.number) ?? 0)
        let on = shell?.desktop.windowsNow().contains { seen in !seen.minimized && seen.frame.contains(point) }
        return on == false ? .object([:]) : none("this host gives no page a scroll")
    }

    // The desktop as the person sees it: `{ active, attention, title }`, the active mod by its id, left out where there
    // is none, the mods that ask for attention, and the title of the desktop's window, as the shell titles it. With
    // `seat` asked, those of the user at that seat and no title, which is the desktop window's.
    private func desktopSeen(_ seat: String?) -> JSONValue {
        guard let desktop = shell?.desktop, let window = desktopWindow else { return none("the shell has not started") }
        var seen: [JSONName: JSONValue] = [
            "attention": .array(desktop.attention(seat ?? Desktop.local).map(JSONValue.string))
        ]
        if seat == nil { seen["title"] = .string(window.title) }
        if let active = desktop.active(seat ?? Desktop.local) { seen["active"] = .string(active) }
        return answers(.object(seen))
    }

    // The notification at the place `place` in what shown answers pressed, `{}`, or `{ none }` where there is none.
    private func press(_ place: Double) -> JSONValue {
        let at = Int(place) - 1
        guard let shown = machine?.shown, shown.indices.contains(at) else {
            return none("no notification was shown at \(Int(place))")
        }
        shown[at].pressed()
        return .object([:])
    }

    // What a look comes to: `{ answers }`, `{ refuses, kind, message }` for a bundle found and not taken or a run
    // refused, or `{ none }` with what the host was given instead.
    private func look(_ asked: [JSONName: JSONValue]) async -> JSONValue {
        guard let deckit, let machine else { return none("deckit was not connected") }
        let what = asked["look"].flatMap(Self.text) ?? ""
        let mod = asked["mod"].flatMap(Self.text) ?? ""
        let seat = asked["seat"].flatMap(Self.text) ?? Desktop.local
        if asked["seat"] != nil, !((try? await deckit.seats().list()) ?? []).contains(where: { $0.id == seat }) {
            return none("no seat \(seat) is open")
        }
        switch what {
        case "opened":
            return answers(.array(machine.opened))

        case "shown":
            return answers(.array(machine.shown.map { shown in
                .object([
                    "title": .string(shown.notification.title),
                    "body": .string(shown.notification.body),
                    "silent": .bool(shown.notification.silent)
                ])
            }))

        case "revealed":
            return answers(.array(machine.revealed.map(JSONValue.string)))

        case "regions":
            return answers(.array((shell?.desktop.childrenNow() ?? []).map { child in
                let frame = child.frame.rounded()
                return .object([
                    "mod": .string(child.mod),
                    "parent": .string(child.parent),
                    "window": child.window.map(JSONValue.string) ?? .null,
                    "frame": .object([
                        "x": .number(frame.x),
                        "y": .number(frame.y),
                        "width": .number(frame.width),
                        "height": .number(frame.height)
                    ])
                ])
            }))

        case "windows":
            let normal = (shell?.desktop.windowsNow(seat) ?? []).map { seen in (seen, "normal") }
            let inBar = (shell?.desktop.panelsNow(seat) ?? []).map { seen in (seen, "panel") }
            let floating = seat == Desktop.local ? shell?.desktop.floatingNow() ?? [] : []
            let over = floating.map { seen in (seen, "overlay") }
            return answers(.array((normal + inBar + over).map { seen, level in
                .object([
                    "mod": .string(seen.mod),
                    "name": seen.name.map(JSONValue.string) ?? .null,
                    "level": .string(level),
                    "frame": .object([
                        "x": .number(seen.frame.x),
                        "y": .number(seen.frame.y),
                        "width": .number(seen.frame.width),
                        "height": .number(seen.frame.height)
                    ]),
                    "key": .bool(seen.key),
                    "minimized": .bool(seen.minimized)
                ])
            }))

        case "desktop" where shell != nil:
            return desktopSeen(asked["seat"].flatMap(Self.text))

        case "worn" where shell != nil:
            guard case let .array(names) = asked["properties"] ?? .null else { return await worn(mod, []) }
            return await worn(mod, names.compactMap(Self.text))

        case "heard", "delegated":
            let (page, none) = await runningPage(of: mod)
            guard let page else { return none }
            return (try? await deckit.channels.ask(page, on: what == "heard" ? Self.heard : Self.delegated))
                ?? self.none("the layer did not answer \(what)")

        case "mods", "mod", "run":
            guard let found = try? await deckit.list() else { return none("deckit read no mods") }
            if what == "mods" { return answers(.array(found.map { one in .string(one.manifest.id) })) }
            guard let one = found.first(where: { one in one.manifest.id == mod }) else {
                return none("no bundle under the id \(mod) was found")
            }
            if let problem = one.problem {
                let refusal = problem as? any Refusal
                var refuses: [JSONName: JSONValue] = [
                    "refuses": .string("read"),
                    "message": .string(refusal?.message ?? problem.localizedDescription)
                ]
                if let kind = refusal?.kind { refuses["kind"] = .string(kind) }
                return .object(refuses)
            }
            if what == "run" { return await runOf(mod) }
            return (try? JSONValue(encoding: one.manifest))
                .map(answers) ?? none("the manifest of \(mod) did not encode")

        default:
            return none("this host answers no look \(what) on the base \(setup.base)")
        }
    }

    // What deckit answers of the mod's latest run: its state, or the refusal at launch it came to. A mod with no run
    // since the start does not run.
    private func runOf(_ mod: String) async -> JSONValue {
        guard let run = try? await deckit?.runs().first(where: { one in one.run.mod == mod })?.run else {
            return answers(.string(RunState.notRunning.rawValue))
        }
        if let refusal = run.refusal {
            return .object([
                "refuses": refusal.stage.map(JSONValue.string) ?? .null,
                "kind": refusal.kind.map(JSONValue.string) ?? .null,
                "message": .string(refusal.message)
            ])
        }
        return answers(.string(run.state.rawValue))
    }

    // What the page of the running run of `mod` wears, or the desktop where `mod` is empty: `{ dark, properties }`,
    // whether its colour scheme is dark, and the value, trimmed, of each custom property of `names` its root holds.
    private func worn(_ mod: String, _ names: [String]) async -> JSONValue {
        if mod.isEmpty, let shell {
            let worn = await shell.worn()
            var properties: [JSONName: JSONValue] = [:]
            for name in names { if let value = worn.properties[name] { properties[JSONName(name)] = .string(value) } }
            return answers(.object(["dark": .bool(worn.dark), "properties": .object(properties)]))
        }
        let (page, none) = await runningPage(of: mod)
        guard let web = (page as? ModPage)?.view as? WKWebView else { return none }
        let source = """
            const style = getComputedStyle(document.documentElement);
            const properties = {};
            for (const name of names) {
                const value = style.getPropertyValue(name).trim();
                if (value) properties[name] = value;
            }
            return JSON.stringify({ dark: style.colorScheme === 'dark', properties });
            """
        let text = try? await web.callAsyncJavaScript(source, arguments: ["names": names], contentWorld: .defaultClient)
        guard let text = text as? String,
            let value = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
        else {
            return self.none("the page of \(mod) answered no look")
        }
        return answers(value)
    }

    // The page of the running run of `mod`, or why there is none.
    private func runningPage(of mod: String) async -> ((any Page)?, JSONValue) {
        guard let deckit else { return (nil, none("deckit was not connected")) }
        let running = try? await deckit.runs().first { one in one.run.mod == mod && one.run.state == .running }
        guard let page = running?.page else { return (nil, none("no run of \(mod) is running")) }
        return (page, .null)
    }

    // Returns `{}` once deckit has taken what the parties did: of each principal a party proved, `{ principal, open }`,
    // the run is not ending while the party's end of its transport connection is `open`, and has ended once it is not.
    private func partiesSettled(_ attached: JSONValue?) async -> JSONValue {
        guard case let .array(each) = attached else { return .object([:]) }
        let parties = each.map(Self.members).map { party in
            (principal: party["principal"].flatMap(Self.text) ?? "", open: party["open"] == .bool(true))
        }
        while let runs = try? await deckit?.runs(),
            parties.contains(where: { party in
                let state = runs.first { one in one.run.mod == party.principal }?.run.state ?? .notRunning
                return party.open ? state == .terminating : state != .notRunning
            }) {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return .object([:])
    }

    // On the base shell, once each running mod's page is quiet, twice over, so that what it was told came to what it
    // asks of the shell before an input or a look.
    private func told() async {
        guard shell != nil, let deckit, let runs = try? await deckit.runs() else { return }
        for _ in 0..<2 {
            for one in runs where one.run.state == .running {
                guard let page = one.page else { continue }
                _ = try? await deckit.channels.ask(page, on: Self.quiet, .object([:]))
            }
        }
    }

    // Returns once no run is between two states: each has started, or has ended. Answers whether one was.
    @discardableResult
    private func runsSettled() async -> Bool {
        var was = false
        while let runs = try? await deckit?.runs(),
            runs.contains(where: { one in one.run.state == .launching || one.run.state == .terminating }) {
            was = true
            try? await Task.sleep(for: .milliseconds(10))
        }
        return was
    }

    // `view` seen, its animation frames running, in a window off every screen, which the system takes for covered:
    // WebKit's setting where it has it.
    static func seen(_ view: NSView) {
        let selector = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")
        guard view.responds(to: selector) else { return }
        typealias Setter = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(view.method(for: selector), to: Setter.self)(view, selector, false)
    }

    private func answers(_ value: JSONValue) -> JSONValue {
        .object(["answers": value])
    }

    private func none(_ why: String) -> JSONValue {
        .object(["none": .string(why)])
    }

    private static func members(_ value: JSONValue) -> [JSONName: JSONValue] {
        guard case let .object(members) = value else { return [:] }
        return members
    }

    private static func text(_ value: JSONValue) -> String? {
        guard case let .string(text) = value else { return nil }
        return text
    }

    private static func number(_ value: JSONValue) -> Double? {
        guard case let .number(number) = value else { return nil }
        return number
    }
}
