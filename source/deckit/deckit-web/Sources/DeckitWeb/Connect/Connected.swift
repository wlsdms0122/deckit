//
//  Connected.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitNative

// Deckit in the app's process, made of its parts (deckit-shell/deckit/connect/main.js), and what a host app reaches of
// it (deckit-shell/deckit/api/index.js). It starts as it is connected: the core, then the services over the passage,
// then the mods. A core that refuses to start is asked nothing more: no mod runs, and `whenStarted` throws why.
@MainActor
public final class Connected {
    // MARK: - Property
    // What the host app answers deckit with, of the machine it runs on.
    public struct Machine {
        let clipboard: any MachineClipboard
        let notifications: any MachineNotifications
        let opening: any MachineOpening
        let app: any MachineApp
        let sitting: any MachineSitting
        let transport: any MachineTransport
        let dialogs: any MachineDialogs
        let keeping: any WebKeeping
        let reaching: (any WebReaching)?
        let maker: any PageMaker

        // `keeping` keeps what the web pages kept, `reaching` says where a request fetched through a web session may
        // go, anywhere where none is given, and `maker` makes each mod's page.
        public init(
            clipboard: any MachineClipboard,
            notifications: any MachineNotifications,
            opening: any MachineOpening,
            app: any MachineApp,
            sitting: any MachineSitting,
            transport: any MachineTransport,
            dialogs: any MachineDialogs,
            keeping: any WebKeeping,
            reaching: (any WebReaching)? = nil,
            maker: any PageMaker
        ) {
            self.clipboard = clipboard
            self.notifications = notifications
            self.opening = opening
            self.app = app
            self.sitting = sitting
            self.transport = transport
            self.dialogs = dialogs
            self.keeping = keeping
            self.reaching = reaching
            self.maker = maker
        }
    }

    // `id` names everything deckit keeps, `name` is what a person reads, `api` the version of the mod contract deckit
    // runs mods with, which the core judges, `key` the app's data key the mods' data stores are named under, and
    // `version` and `source` which deckit this is.
    public struct Config {
        let id: String
        let name: String
        let api: Version
        let key: String
        let version: String
        let source: String

        public init(
            id: String = "deckit",
            name: String = "Deckit",
            api: Version,
            key: String,
            version: String,
            source: String
        ) {
            self.id = id
            self.name = name
            self.api = api
            self.key = key
            self.version = version
            self.source = source
        }
    }

    // `home` is deckit's folder, ~/.config/<id> when none is given, `user` the person's home folder, `ship` the mods
    // the host app ships, installed at every start, `sources` folders of mods read in place, ahead of installed ones,
    // and `downloads` where the web pages download to.
    public struct Folders {
        let home: URL?
        let user: URL
        let ship: [ShippedMod]
        let sources: [URL]
        let downloads: URL

        public init(
            home: URL? = nil,
            user: URL = FileManager.default.homeDirectoryForCurrentUser,
            ship: [ShippedMod] = [],
            sources: [URL] = [],
            downloads: URL
        ) {
            self.home = home
            self.user = user
            self.ship = ship
            self.sources = sources
            self.downloads = downloads
        }
    }

    // The parts made once the core started, as they need what it kept.
    private struct Started: Sendable {
        let runner: Runner
        let mods: Mods
        let seats: Seats
        let mainProcess: MainProcess?
        let native: NativeMaking?
        let services: [any Sendable]
    }

    // The permissions deckit's passages define, in the order of the DECKITs that define them.
    private static let permissions = [
        Permission(
            id: "system.file-handlers",
            name: "File Handlers",
            description: "It can open files in the app for them, which can start programs."
        ),
        Permission(
            id: "system.clipboard-read",
            name: "Clipboard Read",
            description: "It can read what you copied, from any app."
        ),
        Permission(
            id: "system.clipboard-write",
            name: "Clipboard Write",
            description: "It can replace what you copied with text of its own, which you then paste in any app."
        ),
        Permission(
            id: "system.notifications",
            name: "Notifications",
            description: "It can show notifications in the corner of the screen, "
                + "while you are looking at something else."
        )
    ]

    public let id: String
    public let name: String
    private let machine: Machine
    private let config: Config
    private let folders: Folders
    private let permissions: [Permission]
    private let fields: [String]
    private let web: Bool
    private let reader: String?
    private let mainProcess: Bool
    private let system: DeckitSystem
    private let identity = Identity()
    private let requests = Requests()
    private let passage: Passage
    private let setup: Setup
    private let dialog: Dialogs
    private let webDialogs: WebDialogs
    private var webPages: WebPages? // the web pages mods' pages show, made as deckit starts
    private lazy var started = Task { try await start() }
    private lazy var launched = Task { try await started.value.runner.start() }

    // The channels a layer stacked over deckit speaks on.
    public var channels: LayerChannels { passage.layerChannels }
    // Whether a mod's page is shown in a window, as the shell that shows them answers: none is until one answers.
    public var windowShows: @MainActor (any Page) -> Bool = { _ in false }

    // MARK: - Initializer
    private init(
        machine: Machine,
        config: Config,
        folders: Folders,
        web: Bool,
        reader: String?,
        mainProcess: Bool,
        layers: [Layer],
        permissions: [Permission],
        fields: [String]
    ) {
        self.machine = machine
        self.config = config
        self.folders = folders
        self.permissions = Self.permissions + (mainProcess ? [MainProcess.permission] : [])
            + (web ? WebPages.permissions : []) + permissions
        self.fields = (mainProcess ? [NativeMaking.field] : []) + fields
        self.web = web
        self.reader = reader
        self.mainProcess = mainProcess
        id = config.id
        name = config.name
        system = DeckitSystem(id: config.id, home: folders.home, user: folders.user)
        passage = Passage(identity: identity, log: system.log)
        setup = Setup(passage: passage, identity: identity)
        webDialogs = WebDialogs(machine: machine.dialogs)
        dialog = Dialogs(core: system.core, identity: identity, machine: webDialogs)
        if mainProcess { setup.stack(MainProcess.layer) }
        if web { setup.stack(webLayer()) }
        for layer in layers { setup.stack(layer) }
    }

    // MARK: - Public
    // Deckit connected to the host app and started: the mods' modules and native runs on it where `mainProcess` is
    // set and the web engine where `web` is, their layers stacked first, then `layers` over deckit on each mod's page;
    // `permissions` and `fields` are those the layers define after deckit's own, the native layer's and the web
    // engine's, and the manifest fields they name. What each layer keeps between runs is read before any mod starts.
    // Every document of a web page starts with `reader` where given.
    public static func connect(
        machine: Machine,
        config: Config,
        folders: Folders,
        web: Bool = false,
        reader: String? = nil,
        mainProcess: Bool = false,
        layers: [Layer] = [],
        permissions: [Permission] = [],
        fields: [String] = []
    ) -> Connected {
        let connected = Connected(
            machine: machine,
            config: config,
            folders: folders,
            web: web,
            reader: reader,
            mainProcess: mainProcess,
            layers: layers,
            permissions: permissions,
            fields: fields
        )
        _ = connected.launched

        return connected
    }

    // Returns once the background mods have launched, or failed to; throws the core's refusal to start.
    public func whenStarted() async throws {
        try await launched.value
    }

    // `listener` told each request one mod makes of another from now on, before the mod asked has it. Answers its off.
    public func onRequest(_ listener: @escaping @MainActor (ModRequest) -> Void) -> @MainActor () -> Void {
        requests.onRequest(listener)
    }

    // The app quits and starts again.
    public func restart() {
        machine.app.restart()
    }

    // The mods as the core last read them, those it could not read with their problem.
    public func list() async throws -> [Mod] {
        try await system.core.lastRead()
    }

    // The text of the file at `path` in the bundle of `mod`, or nil for none, or one a link takes outside it.
    public func readFile(_ path: String, in mod: String) async throws -> String? {
        try await system.core.readFile(path, in: mod)
    }

    // `listener(id)` is told of a mod installed. Answers its off.
    public func onInstalled(_ listener: @escaping (String) -> Void) async throws -> () -> Void {
        try await started.value.mods.onInstalled(listener)
    }

    // `listener(id)` is told of a mod removed. Answers its off.
    public func onRemoved(_ listener: @escaping (String) -> Void) async throws -> () -> Void {
        try await started.value.mods.onRemoved(listener)
    }

    // `listener` is told as the mods as the core last read them, or their runs, may have changed. Answers its off.
    public func onChange(_ listener: @escaping () -> Void) async throws -> () -> Void {
        try await started.value.mods.onChange(listener)
    }

    // Each mod's latest run and the mod's page: the one the run runs on, or the next run's once it ended.
    public func runs() async throws -> [(run: ModRun, page: (any Page)?)] {
        let runner = try await started.value.runner
        return runner.runs().map { run in (run, identity.page(of: run.mod)) }
    }

    public func launch(_ id: String) async throws {
        try await started.value.runner.launch(id)
    }

    public func quit(_ id: String) async throws {
        try await started.value.runner.quit(id)
    }

    public func relaunch(_ id: String) async throws {
        try await started.value.runner.relaunch([id])
    }

    public func relaunchAll() async throws {
        try await started.value.runner.relaunchAll()
    }

    // The seats deckit keeps open.
    public func seats() async throws -> Seats {
        try await started.value.seats
    }

    // The web pages mods' pages show, nil where the web engine is not on deckit.
    public func web() async throws -> WebPages? {
        _ = try await started.value
        return webPages
    }

    // What shows the pages' dialogs, once (`Dialogs.serve`).
    public func dialogs(
        whose: @escaping (any Page) -> PageOwner?,
        asked: @escaping (AskedDialog) -> Void,
        withdrawn: @escaping (Int) -> Void
    ) throws -> DialogAnswers {
        try dialog.serve(whose: whose, asked: asked, withdrawn: withdrawn)
    }

    // Every run asked to end as the app quits: returns once each has ended, and its modules and every native process
    // left too.
    public func quit() async {
        guard let started = try? await started.value else { return }
        await started.runner.end()
        await started.mainProcess?.whenEnded()
        await started.native?.endAll()
    }

    // MARK: - Private
    // The core starts in deckit's folder, handed the permissions and the manifest fields, installs what the host app
    // ships and reads the mods; the services are made over it, the local seat opens and the dialogs come here, before
    // the runner launches the background mods.
    private func start() async throws -> Started {
        let log = system.log
        log.info("deckit \(config.version) (sources \(config.source))")
        dialog.start()
        let kept: InitializeResult
        do {
            kept = try await system.start(
                ship: folders.ship,
                sources: folders.sources,
                api: config.api,
                permissions: permissions,
                fields: fields
            )
        } catch {
            log.error("deckit did not start: \(error)")
            throw error
        }
        let core = system.core
        for state in setup.stacked().compactMap(\.state) {
            do {
                try await state.load(from: core, log: log)
            } catch {
                log.error("the state \(state.folder) was not read: \(error)")
            }
        }
        let opening = Opening(passage: passage, machine: machine.opening)
        let web = self.web
            ? WebPages(
                passage: passage,
                identity: identity,
                key: config.key,
                id: config.id,
                keeping: machine.keeping,
                downloads: folders.downloads,
                opening: opening,
                clipboard: machine.clipboard,
                reaching: machine.reaching,
                dialogs: webDialogs,
                reader: reader
            )
            : nil
        webPages = web
        let maker = web.map { web in WebMaking(maker: machine.maker, web: web) } ?? machine.maker
        let native = self.mainProcess
            ? NativeMaking(maker: maker, passage: passage, log: { name, line in log.info(line, from: name) })
            : nil
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: native ?? maker,
            timeout: kept.timeout,
            log: log
        )
        let mainProcess = self.mainProcess
            ? MainProcess(
                core: core,
                passage: passage,
                identity: identity,
                runner: runner,
                timeout: kept.timeout,
                log: log,
                shown: { [weak self] page in self?.windowShows(page) ?? false }
            )
            : nil
        let storage = ModStorage(key: config.key, id: config.id)
        let mods = Mods(
            core: core,
            passage: passage,
            identity: identity,
            runner: runner,
            requests: requests,
            setup: setup,
            storage: storage,
            log: log
        )
        let seats = Seats(
            core: core,
            passage: passage,
            identity: identity,
            runner: runner,
            machine: machine.sitting,
            kept: kept.seats,
            name: config.name,
            log: log
        )
        let outside = Outside(
            core: core,
            passage: passage,
            runner: runner,
            seats: seats,
            transport: machine.transport,
            path: system.home.folder.appending(path: "deckit.sock").path(percentEncoded: false),
            log: log
        )
        let about = About(version: config.version, source: config.source, name: config.name, home: folders.user)
        let services: [any Sendable] = [
            PageLog(passage: passage, identity: identity, log: log),
            Records(core: core, passage: passage, identity: identity),
            Values(storage: storage, passage: passage, identity: identity),
            Connections(core: core, passage: passage, identity: identity, runner: runner, requests: requests),
            Events(core: core, passage: passage, identity: identity, runner: runner, log: log),
            Contributions(core: core, passage: passage, identity: identity),
            Clipboard(passage: passage, machine: machine.clipboard),
            Notifications(passage: passage, machine: machine.notifications, log: log),
            Runtime(passage: passage, about: about, kept: kept, log: log, machine: machine.app),
            outside,
            opening
        ]
        await seats.start()
        await mods.start()
        outside.start()

        return Started(
            runner: runner,
            mods: mods,
            seats: seats,
            mainProcess: mainProcess,
            native: native,
            services: services
        )
    }

    // The web engine's layer, handed the prefix the mod's sessions are spelled under, keeping what the web pages keep
    // of each mod.
    private func webLayer() -> Layer {
        let id = config.id
        return Layer(
            name: "web",
            setup: { mod in .object(["sessions": .string("persist:\(id):\(mod):")]) },
            keeps: Layer.Keeps(
                kept: { [weak self] mod in self?.webPages?.kept(mod) ?? false },
                erase: { [weak self] mod in await self?.webPages?.erase(mod) }
            )
        )
    }
}
