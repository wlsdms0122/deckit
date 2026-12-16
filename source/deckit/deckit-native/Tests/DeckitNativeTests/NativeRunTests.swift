//
//  NativeRunTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Network
import Testing
import Deck
import Deckit
import DeckitSystem
import DeckitWire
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

    private let root = FileManager.default.temporaryDirectory.appending(path: "native-run-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let web = WebMaker()
    private let log: Log
    private let passage: Passage
    private let maker: NativeMaking
    // The services each runner carries its connections through, kept while the test lasts.
    private let services = Services()

    // MARK: - Initializer
    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
        maker = NativeMaking(maker: web, passage: passage, grace: .milliseconds(200), log: { _, _ in })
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

    @Test("a mod made with the kit opens a window as it attaches where the shell is stacked, closed at its run's end")
    func kitWindows() async throws {
        // Given
        let sut = try await runner(["s": "kit windows"])
        let records = Records(core: core, passage: passage, identity: identity)
        let setup = Setup(passage: passage, identity: identity)
        setup.stack(Layer(name: "shell"))
        var opened: [[JSONName: JSONValue]] = []
        var closed: [[JSONName: JSONValue]] = []
        try passage.layerChannels.answer(Channels.ShellWindow.open) { payload, _ in
            opened.append(payload)
            return .object(["id": .number(7), "surface": .string("deckit-window-7")])
        }
        try passage.layerChannels.hear(Channels.ShellWindow.close) { payload, _ in closed.append(payload) }

        // When
        try await sut.launch("s")
        let window = try await record("s", "window")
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

    // MARK: - Private
    // A runner over the mods named, each native with the fixture in the mode given, the kit's for a mode `kit <mode>`,
    // or a web mod for none; each native one asks for system.main-process unless `permitted` leaves it out, and each
    // `reaching` names is a system mod granted deckit.reach-mods, and each asks for what `asking` names for it.
    private func runner(
        _ mods: [String: String?],
        permitted: Set<String>? = nil,
        reaching: Set<String> = [],
        asking: [String: [String]] = [:],
        launch: TimeInterval = 20,
        end: TimeInterval = 5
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
            permissions: [MainProcess.permission] + Self.machinePermissions + WebPages.permissions,
            fields: [NativeMaking.field]
        )
        _ = try await core.installShipped()
        _ = try await core.readCatalog()
        let runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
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

@MainActor
private final class Services {
    var kept: [AnyObject] = []
}

// What the web engine keeps, in memory.
@MainActor
private final class Keeping: WebKeeping {
    var values: [String: JSONValue] = [:]

    func read(_ key: String) -> JSONValue? {
        values[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        values[key] = value
    }
}

// A server of the test's own on the machine's loopback, a connection a request: `/set` sets the cookie `a=1`, and any
// other path answers the cookies and `x-asked` header it was sent.
private final class Loopback: @unchecked Sendable {
    // MARK: - Property
    let address: String
    private let listener: NWListener

    // MARK: - Initializer
    private init(listener: NWListener, port: UInt16) {
        self.listener = listener
        self.address = "http://127.0.0.1:\(port)"
    }

    // MARK: - Public
    static func start() async throws -> Loopback {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            answer(connection, Data())
        }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener.port?.rawValue ?? 0)

                case let .failed(error):
                    listener.stateUpdateHandler = nil
                    continuation.resume(throwing: error)

                default:
                    break
                }
            }
            listener.start(queue: .global())
        }

        return Loopback(listener: listener, port: port)
    }

    func stop() {
        listener.cancel()
    }

    // MARK: - Private
    private static func answer(_ connection: NWConnection, _ read: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, done, _ in
            let read = read + (data ?? Data())
            let text = String(decoding: read, as: UTF8.self)
            guard text.contains("\r\n\r\n") || done else { return answer(connection, read) }
            let lines = text.components(separatedBy: "\r\n")
            let path = lines.first?.split(separator: " ").dropFirst().first.map(String.init) ?? "/"
            let header = { (name: String) in
                lines.first { line in line.lowercased().hasPrefix(name + ":") }
                    .map { line in line.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) } ?? ""
            }
            let (head, body) = if path == "/set" {
                ("200 OK\r\nSet-Cookie: a=1; Path=/; Max-Age=600", Data("set".utf8))
            } else {
                ("200 OK", Data("cookie: \(header("cookie")); asked: \(header("x-asked"))".utf8))
            }
            let answer = Data("HTTP/1.1 \(head)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8)
            connection.send(content: answer + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}

// Makes a page for each web mod, keeping which mods it was asked for: a stand-in for a mod `standing` names, exporting
// what it maps the mod to, and a page that never loads for any other.
@MainActor
private final class WebMaker: PageMaker {
    var standing: [String: JSONValue] = [:]
    private(set) var asked: [String] = []
    private(set) var pages: [String: StandIn] = [:]

    func page(for mod: Mod) -> any Page {
        let id = mod.manifest.id
        asked.append(id)
        guard let exports = standing[id] else { return Unloaded() }
        let page = StandIn(own: id, exports: exports)
        pages[id] = page
        return page
    }
}

@MainActor
private final class Unloaded: Page {
    weak var listener: (any PageListener)?
    var isGone = false

    func load() {}
    func tell(_ message: JSONValue) {}
    func close() {
        isGone = true
    }
}
