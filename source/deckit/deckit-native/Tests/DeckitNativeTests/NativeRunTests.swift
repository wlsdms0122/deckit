//
//  NativeRunTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import IOSurface
import Network
import QuartzCore
import Testing
import Deck
import Deckit
import DeckitSystem
import DeckitWire
import DeckitShell
@testable import DeckitWeb
@testable import DeckitNative

// Native runs through the runner, each mod's main the fixture mod in the way the test names: its process stands for
// its page, from the launch to the end.
@MainActor
@Suite("NativeRun", .timeLimit(.minutes(1)))
struct NativeRunTests {
    // MARK: - Property
    // The kit's mod fixture, built beside the tests' bundle.
    private static let kit = Bundle(for: WebMaker.self).bundleURL.deletingLastPathComponent().appending(
        path: "DeckitKitModFixture"
    )
    // The permissions of the machine's channels, which a mod asks for as it does those of the app.
    private static let machinePermissions = [
        Permission(id: "system.file-handlers", name: "File Handlers", description: "to test"),
        Permission(id: "system.clipboard-read", name: "Clipboard Read", description: "to test"),
        Permission(id: "system.clipboard-write", name: "Clipboard Write", description: "to test"),
        Permission(id: "system.notifications", name: "Notifications", description: "to test")
    ]
    // The permissions of the shell's channels the kit's mod asks for.
    private static let shellPermissions = [
        Permission(id: "deckit.panel-windows", name: "Panel Windows", description: "to test"),
        Permission(id: "deckit.seats", name: "Seats", description: "to test"),
        Permission(id: "deckit.spaces", name: "Spaces", description: "to test")
    ]

    private let root = FileManager.default.temporaryDirectory.appending(path: "native-run-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let web = WebMaker()
    private let log: Log
    private let passage: Passage
    private let maker: NativeMaking
    private let lines = ProcessLines()
    // The services each runner carries its connections through, kept while the test lasts.
    private let services = Services()

    // MARK: - Initializer
    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
        let lines = lines
        maker = NativeMaking(maker: web, passage: passage, grace: .milliseconds(200), layered: false, log: lines.add)
    }

    // MARK: - Test
    @Test("a native run launches as its process asks load and says it started, and its stop ends the process")
    func launchRuns() async throws {
        // Given
        let sut = try await runner(["a": "runs"])

        // When
        try await sut.launch("a")
        let run = try #require(sut.runOf("a"))
        let state = run.state
        let process = try #require(maker.processes("a").first)
        let alive = isAlive(process)
        try await sut.quit("a")

        // Then
        #expect(state == .running)
        #expect(alive)
        #expect(run.state == .notRunning)
        try await until { maker.processes("a").isEmpty }
        #expect(!isAlive(process))
    }

    // The run that did not launch ends with its page, and its sandbox gets a new one, made again by the maker.
    @Test("a mod without native is the page of the maker given")
    func webUnchanged() async throws {
        // Given
        let sut = try await runner(["w": nil], launch: 0.3)

        // When
        _ = await thrown { try await sut.launch("w") }

        // Then
        #expect(!web.asked.isEmpty && web.asked.allSatisfy { $0 == "w" })
        #expect(maker.processes("w").isEmpty)
    }

    @Test("a native mod that does not ask for system.main-process, or whose main is no executable, does not launch")
    func refusedLaunch() async throws {
        // Given
        let sut = try await runner(["a": "runs", "b": "runs"], permitted: ["b"])
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o644],
            ofItemAtPath: root.appending(path: "source/b/main").path(percentEncoded: false)
        )

        // When
        let unpermitted = await thrown { try await sut.launch("a") }
        let unexecutable = await thrown { try await sut.launch("b") }

        // Then
        #expect(unpermitted?.message.contains("a native mod runs only with system.main-process") == true)
        #expect(unexecutable?.message.contains("main is no executable in the mod's folder") == true)
        #expect(sut.runOf("a")?.state == .notRunning && sut.runOf("b")?.state == .notRunning)
    }

    @Test("a process that does not ask load in the launch time is ended with its run")
    func launchTimesOut() async throws {
        // Given
        let sut = try await runner(["a": "silent"], launch: 0.5)

        // When
        let error = await thrown { try await sut.launch("a") }

        // Then
        #expect(error != nil)
        #expect(sut.runOf("a")?.state == .notRunning)
        try await until { maker.processes("a").isEmpty }
    }

    @Test("a process that answers no stop in its end time is ended with its group, SIGKILL after the grace")
    func hangEnded() async throws {
        // Given
        let sut = try await runner(["a": "hang"], end: 0.3)
        try await sut.launch("a")
        let process = try #require(maker.processes("a").first)

        // When
        try await sut.quit("a")

        // Then
        #expect(sut.runOf("a")?.state == .notRunning)
        try await until { !isAlive(process) }
    }

    @Test("a process that ends unasked, or whose stream ends, crashes its run, and a relaunch is a new process")
    func crashRelaunches() async throws {
        // Given
        let sut = try await runner(["a": "crash", "b": "closes"])
        var told: [String] = []
        sut.observe { notification, run in told.append("\(run.mod) \(notification) \(run.number)") }
        for id in ["a", "b"] {
            try await sut.launch(id)
            let first = try #require(maker.processes(id).first)
            let crashed = try #require(sut.runOf(id))

            // When
            try await until { told.contains("\(id) didTerminate 1") }
            try await until { !isAlive(first) }
            try await sut.launch(id)
            let second = maker.processes(id).last

            // Then
            #expect(crashed.problem?.contains("its page ended") == true, "\(id)")
            #expect(second != nil && second != first, "\(id)")
        }
        await sut.end()
        await maker.endAll()
    }

    @Test("the app's quit ends every run, then every process left")
    func quitEndsAll() async throws {
        // Given
        let sut = try await runner(["a": "runs", "b": "hang"], end: 0.3)
        try await sut.launch("a")
        try await sut.launch("b")
        let processes = maker.processes("a") + maker.processes("b")

        // When
        await sut.end()
        await maker.endAll()

        // Then
        #expect(processes.count == 2)
        #expect(processes.allSatisfy { !isAlive($0) })
    }

    @Test("a mod made with the kit starts, ends at its stop in time, refuses with its problem, and relaunches")
    func kitRuns() async throws {
        // Given
        let sut = try await runner(["a": "kit runs", "b": "kit crash", "c": "kit refuses"])
        var told: [String] = []
        sut.observe { notification, run in told.append("\(run.mod) \(notification) \(run.number)") }

        // When
        try await sut.launch("a")
        let state = sut.runOf("a")?.state
        let process = try #require(maker.processes("a").first)
        let clock = ContinuousClock()
        let quitting = clock.now
        try await sut.quit("a")
        let quit = clock.now - quitting
        try await sut.launch("b")
        let first = try #require(maker.processes("b").first)
        try await until { told.contains("b didTerminate 1") }
        try await sut.launch("b")
        let second = maker.processes("b").last
        let refusal = await thrown { try await sut.launch("c") }

        // Then
        #expect(state == .running)
        #expect(quit < .seconds(2))
        try await until { !isAlive(process) }
        #expect(second != nil && second != first)
        #expect(refusal != nil)
        #expect(sut.runOf("c")?.problem == "its start threw: it refuses")
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit keeps its records across a relaunch and hears the event it says")
    func kitHandle() async throws {
        // Given
        let sut = try await runner(["d": "kit handle"])
        let records = Records(core: core, passage: passage, identity: identity)
        let events = Events(core: core, passage: passage, identity: identity, runner: sut, log: log)

        // When
        try await sut.launch("d")
        let heard = try await record("d", "heard")
        try await sut.quit("d")
        try await sut.launch("d")
        let count = try await record("d", "count", .number(2))

        // Then
        #expect(heard == .array([.string("hi")]))
        #expect(count == .number(2))
        withExtendedLifetime((records, events)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a page calls the export of a mod made with the kit, and the function it answers, until it lets it go")
    func kitConnects() async throws {
        // Given
        web.standing["w"] = .object(["ping": .bool(true)])
        let sut = try await runner(["w": nil, "k": "kit connects"], reaching: ["w", "k"])
        let events = Events(core: core, passage: passage, identity: identity, runner: sut, log: log)
        let records = Records(core: core, passage: passage, identity: identity)
        try await sut.launch("w")
        let page = try #require(web.pages["w"])
        try await until { page.isBegun }
        try await sut.launch("k")
        let run = page.run
        page.tell("deckit-shell:event-listen", .object(["run": run, "names": .array([.string("k:made")])]))

        // When
        let reached = await page.ask("deckit-shell:connection-reach", .object([
            "run": run, "lifecycle": .number(0), "target": .string("k")
        ]))
        let connected = try #require(try await page.told("deckit-shell:connection-connected").first?.members)
        let connection = try #require(connected["id"])
        let make = try #require(connected["exports"]?.members?["references"]?.items?.first?.items?.last)
        func call(_ number: JSONValue) async -> JSONValue {
            await page.ask("deckit-shell:connection-call", .object([
                "run": run,
                "connection": connection,
                "number": number,
                "args": .object(["value": .array([]), "references": .array([])])
            ]))
        }
        let made = await call(make)
        let returned = made.members?["value"]?.members?["returned"]
        let function = try #require(returned?.members?["references"]?.items?.first?.items?.last)
        let called = await call(function)
        let heard = try await page.told("deckit-shell:event").first
        page.tell("deckit-shell:connection-release", .object([
            "run": run, "connection": connection, "number": function, "count": .number(1)
        ]))
        try await Task.sleep(for: .milliseconds(100))
        let after = await call(function)
        let kept = try await record("k", "reached")

        // Then
        #expect(reached == .object(["value": .null]))
        #expect(connected["name"] == .string("k"))
        #expect(returned?.members?["value"] == .null)
        #expect(called.members?["value"] == .object([
            "returned": .object(["value": .string("made"), "references": .array([])])
        ]))
        #expect(heard?.members?["name"] == .string("k:made"))
        #expect(after.members?["error"] != nil)
        #expect(kept == .object(["ping": .bool(true)]))
        withExtendedLifetime((events, records)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit keeps its values across a relaunch where its pages keep theirs, gone once erased")
    func kitValues() async throws {
        // Given
        let sut = try await runner(["v": "kit values"])
        let storage = ModStorage(key: UUID().uuidString, id: "native-run-tests")
        let values = Values(storage: storage, passage: passage, identity: identity)
        let records = Records(core: core, passage: passage, identity: identity)

        // When
        try await sut.launch("v")
        _ = try await record("v", "count", .number(1))
        try await sut.quit("v")
        try await sut.launch("v")
        let kept = try await record("v", "count", .number(2))
        let counted = try await storage.count(of: "v")
        try await sut.quit("v")
        try await storage.clear(of: "v")
        try await sut.launch("v")
        let erased = try await record("v", "count", .number(1))

        // Then
        #expect(kept == .number(2))
        #expect(counted == 1)
        #expect(erased == .number(1))
        withExtendedLifetime((values, records)) {}
        await sut.end()
        await maker.endAll()
        try await storage.clear(of: "v")
    }

    @Test("a mod made with the kit reaches the machine on a page's channels, and is refused as a page is")
    func kitMachine() async throws {
        // Given
        let machine = RecordingMachine()
        let sut = try await runner(
            ["m": "kit machine", "n": "kit machine"],
            reaching: ["m"],
            asking: ["m": Self.machinePermissions.map(\.id) + ["deckit.mods"]]
        )
        let storage = ModStorage(key: UUID().uuidString, id: "native-run-tests")
        let services: [AnyObject] = [
            Records(core: core, passage: passage, identity: identity),
            Clipboard(passage: passage, machine: machine),
            Notifications(passage: passage, machine: machine, log: log),
            Opening(passage: passage, machine: machine),
            Contributions(core: core, passage: passage, identity: identity),
            Mods(
                core: core,
                passage: passage,
                identity: identity,
                runner: sut,
                requests: Requests(),
                setup: Setup(passage: passage, identity: identity),
                storage: storage,
                log: log
            )
        ]

        // When
        try await sut.launch("m")
        let permitted = try #require(try await record("m", "machine").members)
        machine.press(0)
        let pressed = try await record("m", "pressed")
        try await sut.launch("n")
        let refused = try #require(try await record("n", "machine").members)

        // Then
        #expect(permitted["file"] == .string("file:///a%20b/c%23d"))
        #expect(permitted["path"] == .string("/a b/c#d"))
        #expect(permitted["write"] == .null)
        #expect(permitted["read"] == .string("copied"))
        #expect(permitted["web"] == .null)
        #expect(permitted["open"] == .null)
        #expect(permitted["list"]?.items?.isEmpty == false)
        #expect(permitted["onChange"] == .null)
        #expect(permitted["contributions"] == .string("NOT_OWNER"))
        #expect(permitted["empty"] == .string("INVALID_ARGUMENT"))
        #expect(permitted["show"] == .bool(true))
        #expect(pressed == .bool(true))
        #expect(machine.asked == [
            "write copied",
            "read",
            "web https://example.com/ true",
            "file /a b/c#d false",
            "show t b false",
            "web https://example.com/ true"
        ])
        for member in ["write", "read", "open", "list", "onChange", "show"] {
            #expect(refused[JSONName(member)] == .string("NOT_PERMITTED"), "\(member)")
        }
        #expect(refused["web"] == .null)
        withExtendedLifetime(services) {}
        await sut.end()
        await maker.endAll()
        try await storage.clear(of: "m")
        try await storage.clear(of: "n")
    }

    @Test("a mod made with the kit has its web sessions and downloads where the web engine is stacked, none elsewhere")
    func kitWeb() async throws {
        // Given
        let server = try await Loopback.start()
        defer { server.stop() }
        let mode = "kit web \(server.address)"
        let sut = try await runner(
            ["o": mode, "m": mode, "n": mode],
            asking: ["m": WebPages.permissions.map(\.id)]
        )
        let machine = RecordingMachine()
        let keeping = Keeping()
        let finished = JSONValue.object(["id": .string("d"), "state": .string("finished"), "path": .string("/d")])
        keeping.values["web-downloads"] = .object(["m": .array([finished])])
        let setup = Setup(passage: passage, identity: identity)
        let web = WebPages(
            passage: passage,
            identity: identity,
            key: UUID().uuidString,
            id: "native-run-tests",
            keeping: keeping,
            downloads: root.appending(path: "downloads"),
            opening: Opening(passage: passage, machine: machine),
            clipboard: machine
        )
        let records = Records(core: core, passage: passage, identity: identity)
        let download = JSONValue.object(["id": .string("e"), "state": .string("downloading")])

        // When
        try await sut.launch("o")
        let none = try await record("o", "web")
        setup.stack(Layer(name: "web"))
        try await sut.launch("m")
        let called = try #require(try await record("m", "web").members)
        let session = WebSession(mod: "m", name: "main")
        let allowed = web.permits(session, origin: server.address, name: "notifications")
        let revoked = web.permits(session, origin: server.address, name: "microphone")
        passage.tell(try #require(identity.page(of: "m")), on: Channels.WebEngine.downloaded, download)
        let told = try await record("m", "told")
        try await sut.launch("n")
        let refused = try #require(try await record("n", "web").members)

        // Then
        #expect(none == .string("none"))
        #expect(called["same"] == .bool(true))
        #expect(called["misnamed"] == .string("INVALID_ARGUMENT"))
        #expect(called["set"] == .number(200))
        #expect(called["echo"] == .string("cookie: a=1; asked: yes"), "a fetch sends the cookies the session keeps")
        for member in ["trust", "allow", "revoke", "clear"] {
            #expect(called[JSONName(member)] == .null, "\(member)")
        }
        #expect(called["cleared"] == .string("cookie: ; asked: yes"), "a clear empties the session")
        #expect(called["list"] == .array([finished]))
        #expect(called["remove"] == .bool(true))
        #expect(allowed && !revoked)
        #expect(told == download)
        for member in ["set", "echo", "trust", "allow", "revoke"] {
            #expect(refused[JSONName(member)] == .string("NOT_PERMITTED"), "\(member)")
        }
        withExtendedLifetime(records) {}
        await sut.end()
        await maker.endAll()
        await web.erase("m")
        await web.erase("n")
    }

    @Test(
        "a kit mod opens a window as it attaches where the shell is stacked, and hears a state told before it answered"
    )
    func kitWindows() async throws {
        // Given
        let sut = try await runner(["s": "kit windows"])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var opened: [[JSONName: JSONValue]] = []
        var closed: [[JSONName: JSONValue]] = []
        let state: JSONValue = .object([
            "id": .number(7),
            "shown": .bool(true),
            "key": .bool(true),
            "width": .number(640),
            "height": .number(480),
            "titleBar": .null,
            "room": .null
        ])
        try passage.layerChannels.answer(Channels.ShellWindow.open) { [passage] payload, page in
            opened.append(payload)
            try passage.layerChannels.tell(page, on: Channels.ShellWindow.state, state)
            return .object(["id": .number(7), "surface": .string("deckit-window-7")])
        }
        try passage.layerChannels.hear(Channels.ShellWindow.close) { payload, _ in closed.append(payload) }

        // When
        try await sut.launch("s")
        let window = try await record("s", "window")
        _ = try await record("s", "events", .array([.string("didAppear"), .string("didBecomeKey")]))
        let closedBefore = closed
        try await sut.quit("s")
        try await until { !closed.isEmpty }

        // Then
        #expect(opened.map { $0["name"] } == [.string("main")])
        #expect(window == .number(7))
        #expect(closedBefore.isEmpty)
        #expect(closed == [["id": .number(7)]])
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit opens a panel under an anchor and one at a place, moves it and hears its state")
    func kitPanels() async throws {
        // Given
        let sut = try await runner(["s": "kit panels"], asking: ["s": ["deckit.panel-windows"]])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var opened: [String: [JSONName: JSONValue]] = [:]
        var opener: (any Page)?
        var toggled: [[JSONName: JSONValue]] = []
        var resized: [[JSONName: JSONValue]] = []
        try passage.layerChannels.answer(Channels.ShellWindow.open) { payload, page in
            guard case let .string(name)? = payload["name"] else { return .null }
            opened[name] = payload
            opener = page
            return .object(["id": .number(name == "placed" ? 8 : 7), "surface": .string("deckit-window-\(name)")])
        }
        try passage.layerChannels.hear(Channels.ShellWindow.close) { _, _ in }
        try passage.layerChannels.hear(Channels.ShellWindow.toggle) { payload, _ in toggled.append(payload) }
        try passage.layerChannels.hear(Channels.ShellWindow.resize) { payload, _ in resized.append(payload) }

        // When
        try await sut.launch("s")
        _ = try await record("s", "panel", .number(8))
        try await until { !resized.isEmpty }
        let page = try #require(opener)
        let room: JSONValue = .object(["width": .number(120), "height": .number(24)])
        let shown: JSONValue = .object([
            "id": .number(8),
            "shown": .bool(true),
            "key": .bool(true),
            "width": .number(320),
            "height": .number(200),
            "room": .null
        ])
        let resigned: JSONValue = .object([
            "id": .number(8),
            "shown": .bool(true),
            "key": .bool(false),
            "width": .number(300),
            "height": .number(200),
            "room": room
        ])
        try passage.layerChannels.tell(page, on: Channels.ShellWindow.state, shown)
        try passage.layerChannels.tell(page, on: Channels.ShellWindow.state, resigned)
        try passage.layerChannels.tell(page, on: Channels.ShellWindow.closed, .object(["id": .number(8)]))
        let events: JSONValue = .array([
            "didAppear", "didBecomeKey", "didResignKey", "didResize", "didChangeRoom", "didDisappear", "didClose"
        ].map(JSONValue.string))
        _ = try await record("s", "events", events)
        try await sut.quit("s")

        // Then
        let anchored = try #require(opened["anchored"])
        let placed = try #require(opened["placed"])
        #expect(anchored["level"] == .string("panel"))
        #expect(anchored["anchor"] == .object(["mod": .string("o"), "id": .string("slot")]))
        #expect(anchored["activates"] == .bool(false))
        #expect(anchored["place"] == nil)
        #expect(placed["place"] == .string("top-right"))
        #expect(placed["activates"] == .bool(true))
        #expect(placed["anchor"] == nil)
        #expect(toggled == [["id": .number(8)], ["id": .number(8)]])
        #expect(resized == [["id": .number(8), "width": .number(320), "height": .number(200)]])
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit lists the seats, follows one and hears a change of who sits")
    func kitSeats() async throws {
        // Given
        let sut = try await runner(["s": "kit seats"], asking: ["s": ["deckit.seats"]])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var watcher: (any Page)?
        var followed: [JSONValue?] = []
        let seats: JSONValue = .array(["a", "b"].map { id in
            .object([
                "id": .string(id),
                "name": .string("Seat \(id)"),
                "colour": .string("#336699"),
                "idle": .bool(false),
                "following": .bool(false)
            ])
        })
        try passage.layerChannels.answer(Channels.ShellSeats.read) { _, _ in .object(["seats": seats]) }
        try passage.layerChannels.answer(Channels.ShellSeats.watch) { _, page in
            watcher = page
            return .null
        }
        try passage.layerChannels.answer(Channels.ShellSeats.follow) { payload, _ in
            followed.append(payload["seat"])
            return .bool(true)
        }

        // When
        try await sut.launch("s")
        let listed = try await record("s", "seats")
        let page = try #require(watcher)
        _ = try await passage.layerChannels.ask(page, on: Channels.ShellSeats.changed)
        let changes = try await record("s", "changes", .number(1))
        let follows = try await record("s", "followed")
        try await sut.quit("s")

        // Then
        #expect(listed == .array([.string("a"), .string("b")]))
        #expect(changes == .number(1))
        #expect(follows == .bool(true))
        #expect(followed == [.string("b")])
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit lists the apps, opens and quits one, asks an icon and whether the app is in front")
    func kitApps() async throws {
        // Given
        let sut = try await runner(["s": "kit apps"], reaching: ["s"], asking: ["s": ["deckit.mods"]])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var watcher: (any Page)?
        var asked: [String] = []
        let apps: JSONValue = .array(["a", "b"].map { id in
            .object([
                "id": .string(id),
                "name": .string("App \(id)"),
                "icon": .string("icon-\(id)"),
                "keywords": .array([]),
                "open": .bool(id == "b"),
                "attention": .bool(false)
            ])
        })
        try passage.layerChannels.answer(Channels.ShellApps.list) { _, _ in apps }
        try passage.layerChannels.answer(Channels.ShellApps.recent) { _, _ in .array([.string("b")]) }
        try passage.layerChannels.answer(Channels.ShellApps.icon) { payload, _ in
            if case let .string(id)? = payload["id"] { return .string("icon-\(id)") }
            return .string("")
        }
        try passage.layerChannels.answer(Channels.ShellKey.active) { _, _ in .bool(true) }
        try passage.layerChannels.answer(Channels.ShellApps.open) { payload, _ in
            asked.append("open \(payload["id"] ?? .null)")
            return .null
        }
        try passage.layerChannels.answer(Channels.ShellApps.quit) { payload, _ in
            asked.append("quit \(payload["id"] ?? .null)")
            return .null
        }
        try passage.layerChannels.answer(Channels.ShellApps.watch) { _, page in
            watcher = page
            return .null
        }

        // When
        try await sut.launch("s")
        let listed = try await record("s", "apps")
        let page = try #require(watcher)
        _ = try await passage.layerChannels.ask(page, on: Channels.ShellApps.changed)
        let changes = try await record("s", "changes", .number(1))
        let recent = try await record("s", "recent")
        let icon = try await record("s", "icon")
        let active = try await record("s", "active")
        try await sut.quit("s")

        // Then
        #expect(listed == .array([.string("a"), .string("b")]))
        #expect(changes == .number(1))
        #expect(recent == .array([.string("b")]))
        #expect(icon == .string("icon-b"))
        #expect(active == .bool(true))
        #expect(asked == ["open \(JSONValue.string("b"))", "quit \(JSONValue.string("b"))"])
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit asks the shell's spaces over the channels the shell answers, and hears them change")
    func kitSpaces() async throws {
        // Given
        let sut = try await runner(["s": "kit spaces"], reaching: ["s"], asking: ["s": ["deckit.spaces"]])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var watcher: (any Page)?
        var asked: [String] = []
        let told: JSONValue = .object([
            "spaces": .array([
                .object([
                    "id": .string("a"),
                    "name": .string("One"),
                    "background": .null,
                    "seats": .array([.string("s1")]),
                    "windows": .array([
                        .object([
                            "id": .number(4),
                            "mod": .string("m"),
                            "frame": .object([
                                "x": .number(1),
                                "y": .number(2),
                                "width": .number(3),
                                "height": .number(4)
                            ])
                        ])
                    ])
                ])
            ]),
            "size": .object(["width": .number(800), "height": .number(600)])
        ])
        let answered: [Channel] = [
            Channels.ShellSpaces.add,
            Channels.ShellSpaces.rename,
            Channels.ShellSpaces.setBackground,
            Channels.ShellSpaces.reorder,
            Channels.ShellSpaces.moveWindow,
            Channels.ShellSpaces.go,
            Channels.ShellSpaces.remove
        ]
        for channel in answered {
            try passage.layerChannels.answer(channel) { _, _ in
                asked.append(channel.name)
                return told
            }
        }
        try passage.layerChannels.answer(Channels.ShellSpaces.read) { _, _ in told }
        try passage.layerChannels.answer(Channels.ShellSpaces.watch) { _, page in
            watcher = page
            return .null
        }

        // When
        try await sut.launch("s")
        let spaces = try await record("s", "spaces")
        let page = try #require(watcher)
        _ = try await passage.layerChannels.ask(page, on: Channels.ShellSpaces.changed)
        let changes = try await record("s", "changes", .number(1))
        let size = try await record("s", "size")
        let windows = try await record("s", "windows")
        try await sut.quit("s")

        // Then
        #expect(spaces == .array([.string("a One [\"s1\"]")]))
        #expect(changes == .number(1))
        #expect(size == .array([.number(800), .number(600)]))
        #expect(windows == .array([.number(4)]))
        #expect(asked == answered.map(\.name))
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("a mod made with the kit renders its SwiftUI view over the frames carrier, held by the app at its size")
    func kitFrames() async throws {
        // Given
        let sut = try await runner(["s": "kit frames"])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var opener: (any Page)?
        try passage.layerChannels.answer(Channels.ShellWindow.open) { _, page in
            opener = page
            return .object(["id": .number(7), "surface": .string("deckit-window-7")])
        }
        try passage.layerChannels.hear(Channels.ShellWindow.close) { _, _ in }

        // When
        try await sut.launch("s")
        _ = try await record("s", "window")
        let page = try #require(opener)
        let frames = try #require((page as? any FramesPage)?.frames)
        let size: JSONValue = .object([
            "id": .number(7),
            "width": .number(20),
            "height": .number(10),
            "scale": .number(2)
        ])
        try passage.layerChannels.tell(page, on: Channels.ShellSurface.size, size)
        let shown = { (surface: IOSurfaceRef?) -> Bool in
            surface.map { self.pixels(of: $0, at: [(17, 5)])[0][3] != 0 } ?? false
        }
        for _ in 0..<500 where !shown(frames.surface(of: 7)) {
            try await Task.sleep(for: .milliseconds(10))
        }
        let process = maker.processes("s").first
        let held = frames.surface(of: 7)
        let seen = "child \(String(describing: frames.child)), process \(String(describing: process)), \(lines.all)"
        #expect(held != nil, "\(seen)")
        let surface = try #require(held)
        let pixels = pixels(of: surface, at: [(0, 0), (39, 19), (17, 5)])
        try await sut.quit("s")

        // Then
        #expect(IOSurfaceGetWidth(surface) == 40)
        #expect(IOSurfaceGetHeight(surface) == 20)
        let colour: [UInt8] = [0x20, 0x40, 0xC0, 0xFF]
        let near = pixels.allSatisfy { pixel in zip(pixel, colour).allSatisfy { abs(Int($0) - Int($1)) <= 2 } }
        #expect(near, "\(pixels)")
        #expect(frames.surface(of: 7) === surface)
        #expect((page as? any FramesPage)?.layers == nil)
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await maker.endAll()
    }

    @Test("under the switch a kit mod's surface is shown by a layer context, held by a host naming it, no picture")
    func kitLayer() async throws {
        try await layered { _, layers, context, shown in
            // When
            let layer = CALayer()
            layer.frame = CGRect(x: 0, y: 0, width: 20, height: 10)
            layers.show(7, on: layer)

            // Then
            #expect(shown["carrier"] == .string("layer"))
            #expect(layers.frames.surface(of: 7) == nil)
            #expect(layers.picture(of: 7, size: CGSize(width: 20, height: 10), scale: 2) == nil)
            let host = try #require(layer.sublayers?.first)
            #expect(NSStringFromClass(type(of: host)) == "CALayerHost")
            #expect((host.value(forKey: "contextId") as? NSNumber)?.uint32Value == context)
        }
    }

    // The owner's check on a screen: run only with DECKIT_ON_SCREEN=1 where the window server's capture is permitted.
    @Test(
        "under the switch a kit mod's surface is seen on a screen in its colour, and again once resized",
        .enabled(if: Self.isOnScreen)
    )
    func kitLayerOnScreen() async throws {
        try await layered { page, layers, _, _ in
            // Given
            let window = NSWindow(
                contentRect: CGRect(x: 200, y: 200, width: 20, height: 10),
                styleMask: .borderless,
                backing: .buffered,
                defer: false
            )
            window.isReleasedWhenClosed = false
            let content = NSView(frame: CGRect(x: 0, y: 0, width: 20, height: 10))
            content.wantsLayer = true
            window.contentView = content
            let layer = try #require(content.layer)
            layers.show(7, on: layer)
            let colour: [UInt8] = [0x20, 0x40, 0xC0, 0xFF]

            // When
            window.orderFrontRegardless()
            let first = try await seen(window, at: CGPoint(x: 17, y: 5), near: colour)
            window.setContentSize(CGSize(width: 40, height: 20))
            try passage.layerChannels.tell(page, on: Channels.ShellSurface.size, Self.size(40, 20))
            let resized = try await seen(window, at: CGPoint(x: 35, y: 15), near: colour)
            window.orderOut(nil)

            // Then
            #expect(Self.near(first, colour, by: 8), "\(first)")
            #expect(Self.near(resized, colour, by: 8), "\(resized)")
        }
    }

    // MARK: - Private
    nonisolated private static var isOnScreen: Bool {
        ProcessInfo.processInfo.environment["DECKIT_ON_SCREEN"] == "1" && CGPreflightScreenCaptureAccess()
    }

    private static func near(_ pixel: [UInt8], _ colour: [UInt8], by most: Int) -> Bool {
        pixel.count == 4 && zip(pixel, colour).allSatisfy { abs(Int($0) - Int($1)) <= most }
    }

    private static func size(_ width: Double, _ height: Double) -> JSONValue {
        .object(["id": .number(7), "width": .number(width), "height": .number(height), "scale": .number(2)])
    }

    // A kit mod in `kit frames` run under the switch, its window 7 sized 20 by 10 points, until its process told the
    // context of its surface: `body` is handed the page, its layers, that context and what was told.
    private func layered(
        _ body: @MainActor (any Page, Layers, UInt32, [JSONName: JSONValue]) async throws -> Void
    ) async throws {
        // Given
        let layered = NativeMaking(
            maker: web,
            passage: passage,
            grace: .milliseconds(200),
            layered: true,
            log: lines.add
        )
        let sut = try await runner(["s": "kit frames"], maker: layered)
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var opener: (any Page)?
        try passage.layerChannels.answer(Channels.ShellWindow.open) { _, page in
            opener = page
            return .object(["id": .number(7), "surface": .string("deckit-window-7")])
        }
        try passage.layerChannels.hear(Channels.ShellWindow.close) { _, _ in }
        var told: [JSONName: JSONValue]?
        try passage.layerChannels.hear(Channels.ShellSurface.show) { payload, _ in told = payload }
        defer { withExtendedLifetime((records, setup)) {} }

        // When
        try await sut.launch("s")
        _ = try await record("s", "window")
        let page = try #require(opener)
        let layers = try #require((page as? any FramesPage)?.layers)
        try passage.layerChannels.tell(page, on: Channels.ShellSurface.size, Self.size(20, 10))
        try await until { told != nil }
        let shown = try #require(told)
        if case let .number(number)? = shown["context"], let context = UInt32(exactly: number) {
            layers.shown(7, context: context)
            try await body(page, layers, context, shown)
        } else {
            Issue.record("no context told: \(shown)")
        }
        try await sut.quit("s")
        await sut.end()
        await layered.endAll()
    }

    // The RGBA bytes in sRGB at `point`, in points from its top left, of `window` as the window server draws it, once
    // they are near `colour` or after three seconds.
    private func seen(_ window: NSWindow, at point: CGPoint, near colour: [UInt8]) async throws -> [UInt8] {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let found = try #require(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"))
        let capture = unsafeBitCast(found, to: Capture.self)
        let number = UInt32(window.windowNumber)
        let including: UInt32 = 1 << 3
        let unframed: UInt32 = 1 << 0
        let best: UInt32 = 1 << 3
        var pixel: [UInt8] = []
        for _ in 0..<300 where !Self.near(pixel, colour, by: 8) {
            let image = capture(.null, including, number, unframed | best)?.takeRetainedValue()
            pixel = image.map { rgba(of: $0, at: point, in: window.frame.size) } ?? []
            try await Task.sleep(for: .milliseconds(10))
        }
        return pixel
    }

    // The RGBA bytes in sRGB of `image`, which shows `size` points, at `point` from its top left.
    private func rgba(of image: CGImage, at point: CGPoint, in size: CGSize) -> [UInt8] {
        guard size.width > 0, size.height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return [] }
        var bytes: [UInt8] = [0, 0, 0, 0]
        let scale = CGFloat(image.width) / size.width
        let x = point.x * scale
        let y = CGFloat(image.height) - point.y * scale
        bytes.withUnsafeMutableBytes { pixel in
            let context = CGContext(
                data: pixel.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            context?.draw(image, in: CGRect(x: -x, y: -y, width: CGFloat(image.width), height: CGFloat(image.height)))
        }
        return bytes
    }

    // The BGRA bytes of `surface` at each pixel `points` names, as x and y.
    private func pixels(of surface: IOSurfaceRef, at points: [(Int, Int)]) -> [[UInt8]] {
        IOSurfaceLock(surface, .readOnly, nil)
        defer { IOSurfaceUnlock(surface, .readOnly, nil) }
        let base = IOSurfaceGetBaseAddress(surface)
        let stride = IOSurfaceGetBytesPerRow(surface)
        return points.map { x, y in
            (0..<4).map { base.load(fromByteOffset: y * stride + x * 4 + $0, as: UInt8.self) }
        }
    }

    // A runner over the mods named, each native with the fixture in the mode given, the kit's for a mode `kit <mode>`,
    // or a web mod for none; each native one asks for system.main-process unless `permitted` leaves it out, and each
    // `reaching` names is a system mod granted deckit.reach-mods, and each asks for what `asking` names for it.
    private func runner(
        _ mods: [String: String?],
        permitted: Set<String>? = nil,
        reaching: Set<String> = [],
        asking: [String: [String]] = [:],
        launch: TimeInterval = 20,
        end: TimeInterval = 5,
        maker: NativeMaking? = nil
    ) async throws -> Runner {
        let fixture = try #require(Bundle.module.url(forResource: "mod", withExtension: "sh"))
        let (sources, shipped) = (root.appending(path: "source"), root.appending(path: "ship"))
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        for (id, mode) in mods {
            let folder = (reaching.contains(id) ? shipped : sources).appending(path: id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var manifest = "id = \"\(id)\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main\"\n"
            var permissions = "[permissions]\n"
            if reaching.contains(id) { permissions += "\"deckit.reach-mods\" = \"to test\"\n" }
            for permission in asking[id] ?? [] { permissions += "\"\(permission)\" = \"to test\"\n" }
            if let mode {
                manifest += "native = true\n"
                if permitted?.contains(id) ?? true {
                    permissions += "\"system.main-process\" = \"to test\"\n"
                }
                let main = folder.appending(path: "main")
                let run = if mode.hasPrefix("kit ") {
                    "'\(Self.kit.path(percentEncoded: false))' \(mode.dropFirst(4))"
                } else {
                    "/bin/sh '\(fixture.path(percentEncoded: false))' \(mode)"
                }
                let script = "#!/bin/sh\nexec \(run)\n"
                try Data(script.utf8).write(to: main)
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o755],
                    ofItemAtPath: main.path(percentEncoded: false)
                )
            } else {
                try Data("// \(id)".utf8).write(to: folder.appending(path: "main"))
            }
            try Data((manifest + permissions).utf8).write(to: folder.appending(path: "manifest.toml"))
        }
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: reaching.map { id in ShippedMod(folder: shipped.appending(path: id), system: true) },
            sources: [sources],
            api: try #require(Version("1.0.0")),
            permissions: [MainProcess.permission] + Self.machinePermissions + Self.shellPermissions
                + WebPages.permissions,
            fields: [NativeMaking.field]
        )
        _ = try await core.installShipped()
        _ = try await core.readCatalog()
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker ?? self.maker,
            timeout: RunTimeout(launch: launch, end: end),
            log: log
        )
        services.kept.append(
            Connections(core: core, passage: passage, identity: identity, runner: runner, requests: Requests())
        )

        return runner
    }

    // The record `key` of `mod` once one is kept, and `value` where one is given.
    private func record(_ mod: String, _ key: String, _ value: JSONValue? = nil) async throws -> JSONValue {
        while true {
            if let text = try await core.readRecord(mod: mod, key: key) {
                let kept = try JSONValue(data: Data(text.utf8))
                if value == nil || kept == value { return kept }
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func isAlive(_ process: pid_t) -> Bool {
        kill(process, 0) == 0
    }

    private func until(_ done: () -> Bool) async throws {
        while !done() { try await Task.sleep(for: .milliseconds(10)) }
    }

    private func thrown(_ call: () async throws -> Void) async -> CallError? {
        do {
            try await call()
            return nil
        } catch {
            return error as? CallError
        }
    }
}
