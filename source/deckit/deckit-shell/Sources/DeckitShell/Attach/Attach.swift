//
//  Attach.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb
import DeckitWire

// How a host app puts the shell on deckit, once, as it connects: it hands connect the shell's `layer`, the manifest
// `fields` the shell reads of a mod and the `permissions` it defines. The layer stacks over deckit on each mod's page,
// which so learns the shell is attached and stacks the shell's lifecycle over the system's: attach(shell, deckit,
// frameworks) once the mod has started, detach() as its run ends, the handle `shell` refused ENDED after. The layer
// keeps of a mod the frames its windows were left at, in what it keeps between runs. Once deckit is connected,
// `bind(channels)` binds the shell's channels in the passage, answered over the machine's seam, `serve(deckit)` shows
// the pages' dialogs and reads the apps, and once it started, `bind(web)` shows the web pages shown apart. The
// desktop is laid on the stage the host app hands.
@MainActor
public final class Attach {
    // MARK: - Property
    // The shell's name among the layers stacked over deckit on a mod's page.
    public static let name = "shell"
    // The manifest fields the shell reads of a mod, whether it runs or not: what it is on the desktop, the parent of
    // its view, its icon, the words it is found by, then the styles it gives the pages.
    public static let fields = ["activationPolicy", "view", "icon", "keywords", "styles"]
    // The permissions the shell defines, in the order a person reads them: the windows', the keys', the look's, the
    // seats', then the spaces'.
    public static let permissions = [
        Permission(
            id: "system.overlay-windows",
            name: "Overlay Windows",
            description: "It can show a window of its own over every app's, on every desktop, "
                + "whichever app is in front."
        ),
        Permission(
            id: "deckit.panel-windows",
            name: "Panel Windows",
            description: "It can show a window of its own in the bar across the top of the app's window, and one over "
                + "the desktop, under a spot a mod names for it or at a top corner."
        ),
        Permission(
            id: "deckit.app-keys",
            name: "App Keys",
            description: "Its keys work wherever you are in the app, whatever is in front, "
                + "and are taken from every page there."
        ),
        Permission(
            id: "system.global-keys",
            name: "Global Keys",
            description: "Its keys work in every app, this one in front or not, and are taken from all of them."
        ),
        Permission(
            id: "deckit.shell-keys",
            name: "Shell Keys",
            description: "It can change the keys of the app's desktop.",
            privileged: true
        ),
        Permission(
            id: "deckit.styles",
            name: "Styles",
            description: "It can change how every page in the app looks, other mods' among them, "
                + "and so read what they show."
        ),
        Permission(
            id: "deckit.fonts",
            name: "Fonts",
            description: "It can change the fonts and the text size every mod writes text in."
        ),
        Permission(
            id: "deckit.seats",
            name: "Seats",
            description: "It can see who sits at the desktop, and show the view of one that sits.",
            privileged: true
        ),
        Permission(
            id: "deckit.spaces",
            name: "Spaces",
            description: "It can see the spaces, every window in each and who is where, and make, remove, name and "
                + "order them, and move you and a window between them.",
            privileged: true
        )
    ]

    // The overlay over each page, opened beside a mod's page as its own engine opens a window.
    public let overlay: Overlay
    public let desktop: Desktop
    // What the app gets of the person's input, a key into a window's content being input of its mod, one into no
    // window's of none, and every key pressed going by the shell's keys. The host app starts it, or hands it each
    // event itself.
    public let input: InputMonitor
    // The surface views of native windows, by their windows' surface names.
    public var surfaceViews: [String: SurfaceView] { windows.surfaceViews }

    // `onTitled(title)`: the host app's window is titled `title` from now on, the name of the mod of the desktop's key
    // window, or the app's where none is key.
    public var onTitled: (String) -> Void = { _ in }
    // `onFront()`: the host app's window comes in front of the machine's other apps, and the desktop comes up, as an
    // app that may activate is opened.
    public var onFront: () -> Void {
        get { apps.onFront }
        set { apps.onFront = newValue }
    }

    public var layer: Layer {
        Layer(
            name: Self.name,
            keeps: Layer.Keeps(
                kept: { [desktop] id in desktop.keepsFramesOf(id) },
                erase: { [desktop] id in try await desktop.forgetFramesOf(id) }
            ),
            state: state
        )
    }

    // What the shell keeps between runs, as the person left it.
    private let state: KeptState
    private let screen: any MachineScreen
    private let files: Files
    private let fonts: Fonts
    private let theme: Theme
    private let style: Style
    private let look: Look
    private let windows: Windows
    private let apps: Apps
    private let region: Region
    private let seats: ShellSeats
    private let spaces: ShellSpaces
    private let drop = Drop()
    private let principals: Principals
    // How the pages that open a document beside them are read.
    let read: PageRead
    private let keys: Keys
    private let passedKeys: PassedKeys
    private var titling = 0 // the titles asked: one named after a later was asked is told nothing
    private var seatOf: (String) -> OpenSeat? = { _ in nil } // the seat open whose devices a source names
    private var teller: SeatTeller? // what tells a seat an output

    // MARK: - Initializer
    // `floating`: the machine's windows the overlay windows float in, on its screen; `keys`: the chords it holds over
    // the whole machine.
    public init(
        folders: any MachineFolders,
        reveal: any MachineReveal,
        floating: any MachineFloating & MachineScreen,
        keys machineKeys: any MachineKeys,
        stage: any DesktopStage
    ) {
        let read = PageRead()
        let principals = Principals()
        self.principals = principals
        let allowSurface: Overlay.AllowSurface = { page, name, onOpen in Self.allowSurface(page, name, onOpen) }
        weak var moves: Desktop?
        let took = Self.taking(read) { view, move in moves.map { desktop in Self.move(desktop, view, move) } }
        let overlay = Overlay(allowSurface: allowSurface)
        overlay.took = took
        let state = KeptState(folder: Self.name)
        let desktop = Desktop(stage: stage, machine: floating, overlay: overlay, state: state)
        moves = desktop
        desktop.reducedMotion = floating.reducedMotion
        files = Files(folders: folders, reveal: reveal)
        screen = floating
        let fonts = Fonts(state: state)
        self.fonts = fonts
        let theme = Theme(screen: floating, fonts: fonts)
        self.theme = theme
        let style = Style(modOf: principals.of)
        self.style = style
        look = Look(theme: theme, fonts: fonts, style: style, desktop: desktop)
        self.overlay = overlay
        self.read = read
        self.state = state
        self.desktop = desktop
        let windows = Windows(desktop: desktop, allowSurface: allowSurface, modOf: principals.of)
        overlay.keyboardOf = { [weak windows] page in windows?.keyboardOf(page) ?? page }
        overlay.contentOf = { [weak windows] page, id in windows?.contentOf(page, id) }
        windows.took = took
        windows.sealed = { [weak read] page, key, count in read?.told(page, key: key, count: count) }
        self.windows = windows
        let apps = Apps(desktop: desktop)
        self.apps = apps
        let seats = ShellSeats(desktop: desktop)
        self.seats = seats
        spaces = ShellSpaces(
            desktop: desktop,
            idOf: { [weak seats] seat in seats?.idOf(seat) },
            modOf: principals.of
        )
        let region = Region(icons: { [weak apps] in await apps?.icons() ?? [:] }, modOf: principals.of)
        region.took = took
        self.region = region
        apps.onRead = { [weak region] in region?.read() }
        region.onChange = { [weak desktop] in desktop?.pagePlaced() }
        desktop.children = { [weak region] mod in region?.laid(mod) ?? [] }
        desktop.onChildren = { [weak region] pages in region?.show(pages) }
        let keys = Keys(desktop: desktop, machine: machineKeys, state: state, modOf: principals.of)
        self.keys = keys
        let passedKeys = PassedKeys(keys: keys)
        self.passedKeys = passedKeys
        let input = InputMonitor { [weak passedKeys] _ in passedKeys }
        self.input = input
        windows.unhandled = { [weak input] event in _ = input?.took(event) }
        // The machine's press on a panel window's content presses that panel window (Desktop.pressed(_:on:)).
        input.listeners.append { [weak desktop, weak keys] event, page in
            if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type),
                let content = event.window?.contentView,
                let view = content.hitTest(content.convert(event.locationInWindow, from: nil)) {
                desktop?.pressed(event, on: view)
            }
            guard [.keyDown, .keyUp, .flagsChanged].contains(event.type) else { return }
            keys?.heard(event, in: page)
            guard event.type == .keyDown, let desktop else { return }
            desktop.input((event.window?.firstResponder as? NSView).flatMap(desktop.modOf))
        }
        // An event put by its source reaches the page whether or not a seat open has the source's devices. A key down
        // the page did not handle is passed on as the machine's is (PassedKeys), then goes to the shell's key of its
        // chord for that seat, else for the source, and where none takes it the app's menu does for it in the page
        // alone what it does for the machine's key, a copy or a cut told to that seat.
        desktop.put = { [weak self, weak input, weak passedKeys] page, event in
            guard case let .string(source)? = event["source"] else { return }
            let put = try Put(event)
            let seat = self?.seatOf(source)
            let copied: @MainActor (String) -> Void = { [weak self] text in
                guard let seat else { return }
                _ = try? self?.teller?.tell(seat, of: "clipboard", ["text": .string(text)])
            }
            let putting = { (made: NSEvent) in
                guard let passedKeys else { return }
                let owner = seat?.id ?? source
                input?.putting(made, into: passedKeys, from: page.view, source: owner) { [weak page] made in
                    (page as? ModPage)?.edit(made, copied: copied)
                    (page as? SurfacePage)?.edit(made, copied: copied)
                }
            }
            switch page {
            case let page as ModPage: try page.put(put, source: source, putting: putting)
            case let page as SurfacePage: try page.put(put, source: source, putting: putting)
            case let page as SurfaceView: try page.put(put, seat: seat?.id ?? source, putting: putting)
            default: break
            }
        }
    }

    // MARK: - Public
    // What the desktop wears once the styles read so far are worn: whether its look is dark, and the custom
    // properties on its root.
    public func worn() async -> (dark: Bool, properties: [String: String]) {
        await look.settled()
        return (look.dark, look.properties)
    }

    public func bind(_ channels: LayerChannels) throws {
        principals.channels = channels
        try files.bind(channels)
        try overlay.bind(channels)
        try windows.bind(channels)
        try theme.bind(channels)
        try fonts.bind(channels)
        try style.bind(channels)
        try apps.bind(channels)
        try region.bind(channels)
        try seats.bind(channels)
        try spaces.bind(channels)
        try drop.bind(channels)
        try keys.bind(channels)
        try channels.answer(Channels.ShellKey.active) { [screen] _, _ in .bool(screen.inFront) }
    }

    // The web pages mods' pages show apart, each shown in a window on the desktop, and those they lay in a page, each
    // of the window whose content it is laid over, a key one does not handle going to the page it is laid in first.
    public func bind(_ web: WebPages) {
        web.showApart = { [weak self] apart in self?.windows.show(apart) }
        web.pressed = { [weak self] page in self?.windows.pressed(page) }
        web.placed = { [weak self] _ in self?.desktop.pagePlaced() }
        passedKeys.web = web
        desktop.isLaid = { [weak web] view in web?.isLaid(view) ?? false }
        web.handKeyboard = { [weak self] view in self?.desktop.hand(view) }
        windows.pageFor = { [weak web] page in web?.pageFor(page) }
        windows.placeOf = { [weak web] page in
            web?.placeOf(page).map { place in
                let frame = place.frame
                return (place.over, Rect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height))
            }
        }
    }

    // What the seats' devices do, entering the desktop, and the dialogs the pages ask, once: each of a window's
    // content, or of a page laid in it, up on the desktop over it, answered as it answers, and any other refused. Each
    // request one mod makes of another hands activation on, and the host app's window is titled as its key window's
    // mod changes. The apps, the regions and the styles are read of the mods, and a seat reads the desktop. A mod's
    // page is shown in a window while it, or a surface it opened, is a window's.
    public func serve(_ deckit: Connected) throws {
        apps.serve(deckit)
        region.serve(deckit)
        style.serve(deckit)
        let (desktop, windows) = (desktop, windows)
        deckit.windowShows = { [weak windows] page in
            let surfaces = (page as? ModPage)?.surfaces.values.map { surface -> any Page in surface } ?? []
            return ([page] + surfaces).contains { shown in windows?.windowOf(shown) != nil }
        }
        let shown: @MainActor (AnyObject) -> Bool = { [weak desktop, weak windows] page in
            desktop?.shows(page) == true || (page as? any Page).flatMap { windows?.windowOf($0) } != nil
        }
        let reading = Read(desktop: desktop, pages: read, shown: shown) {
            let mods = (try? await deckit.list()) ?? []
            return Dictionary(mods.map { mod in (mod.manifest.id, mod.manifest.name) }) { first, _ in first }
        }
        desktop.place = { [weak reading] seat, ref in
            guard let reading else { throw CallError("nothing read here has that ref", kind: "GONE", stage: "call") }
            return try await reading.place(seat, ref)
        }
        Task { [weak self, weak desktop] in
            let seats = try await deckit.seats()
            seats.onOpen { [weak desktop] seat in desktop?.sit(Self.idOf(seat), name: seat.user.name) }
            seats.onClose { [weak desktop] seat in desktop?.leave(Self.idOf(seat)) }
            for seat in seats.list() { desktop?.sit(Self.idOf(seat), name: seat.user.name) }
            self?.seats.serve(seats)
            self?.seatOf = { source in seats.list().first { $0.source == source } }
            self?.teller = try seats.serve(
                input: ({ seat, event in try await desktop?.entered(seat.id, event) ?? .null },
                        events: Served.events.mapValues(SeatEvent.init)),
                read: ({ seat, query in try await reading.answer(Self.idOf(seat), query) }, reads: Served.reads),
                tells: Served.tells.mapValues { told in SeatTell(fields: told.fields, on: told.on) }
            )
            reading.tell = { [weak self] mark in
                let told: [JSONName: JSONValue] = ["mark": .number(Double(mark))]
                for seat in seats.list() { _ = try? self?.teller?.tell(seat, of: "changes", told) }
            }
        }
        _ = deckit.onRequest { [weak desktop] request in desktop?.request(from: request.from, to: request.to) }
        desktop.onTitled = { [weak self] mod in self?.title(by: mod, deckit) }
        var answers: DialogAnswers?
        var waiting: [Int: ObjectIdentifier] = [:] // the page each dialog up was asked by, by ask
        reading.waits = { page in waiting.values.contains(ObjectIdentifier(page)) }
        answers = try deckit.dialogs(
            whose: { [weak windows] page in windows?.whose(page) },
            asked: { [weak desktop, weak windows] asked in
                let page = asked.page
                guard let kind = Dialog<Int, Int>.Kind(rawValue: asked.kind),
                    desktop?.askDialog(
                        asked.ask,
                        at: { [weak windows, weak page] in page.flatMap { page in windows?.windowOf(page) } },
                        kind: kind,
                        message: asked.message,
                        value: asked.value,
                        from: asked.from
                    ) == true
                else {
                    answers?.refuse(asked.ask)
                    return
                }
                waiting[asked.ask] = ObjectIdentifier(page)
            },
            withdrawn: { [weak desktop] ask in
                waiting[ask] = nil
                desktop?.withdrawDialog(ask)
            }
        )
        desktop.onDialogAnswer = { ask, answer in
            waiting[ask] = nil
            switch answer {
            case let .text(text): answers?.answer(ask, .string(text))
            case let .flag(flag): answers?.answer(ask, .bool(flag))
            case .null: answers?.answer(ask, .null)
            }
        }
    }

    // MARK: - Private
    // The desktop's id of `seat`: the local seat's its own.
    private static func idOf(_ seat: OpenSeat) -> String {
        seat.local ? Desktop.local : seat.id
    }

    // The host app's window titled by the name `mod` is listed by, or by the app's where `mod` is nil or nameless.
    private func title(by mod: String?, _ deckit: Connected) {
        titling += 1
        let asked = titling
        Task { [weak self] in
            let mods = mod == nil ? [] : ((try? await deckit.list()) ?? [])
            let name = mods.first { one in one.manifest.id == mod }?.manifest.name ?? ""
            guard let self, titling == asked else { return }
            onTitled(name.isEmpty ? deckit.name : name)
        }
    }

    // A document opened beside a mod's page as its own engine opens a window.
    private static func allowSurface(
        _ page: any Page,
        _ name: String,
        _ onOpen: @escaping (any OverlaySurface) -> Void
    ) -> Bool {
        guard let page = page as? ModPage else { return false }
        page.allowSurface(name) { surface in onOpen(surface) }
        return true
    }

    // The move `move` of the window whose content holds `view` on `desktop`, in its points from the press.
    private static func move(_ desktop: Desktop, _ view: NSView, _ move: PageMove) {
        switch move {
        case let .began(pressed):
            desktop.move(holding: view, .began, by: Point(x: 0, y: 0), pressed: Point(x: pressed.x, y: pressed.y))

        case let .changed(by):
            desktop.move(holding: view, .changed, by: Point(x: by.x, y: by.y))

        case let .ended(by):
            desktop.move(holding: view, .ended, by: Point(x: by.x, y: by.y))

        case .doubleClick:
            desktop.doubleClick(holding: view)
        }
    }

    // Each mod's page the shell takes, once: what the readers of the page and its documents seal is told to `read`,
    // and each move its drag regions ask is told to `moved`.
    private static func taking(
        _ read: PageRead,
        moved: @escaping @MainActor (NSView, PageMove) -> Void
    ) -> (any Page) -> Void {
        let taken = NSHashTable<AnyObject>.weakObjects()
        return { [weak read] page in
            guard let page = page as? ModPage, !taken.contains(page) else { return }
            taken.add(page)
            page.onMove = moved
            page.onReader = { page, key, count in
                guard let page = page as? any ReadPage else { return }
                read?.told(page, key: key, count: count)
            }
        }
    }
}
