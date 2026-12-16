//
//  NativeRunTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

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

    @Test("under the switch a kit mod's surface is shown by a layer context, pictured by rendering a host naming it")
    func kitLayer() async throws {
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

        // When
        try await sut.launch("s")
        _ = try await record("s", "window")
        let page = try #require(opener)
        let layers = try #require((page as? any FramesPage)?.layers)
        let size: JSONValue = .object([
            "id": .number(7),
            "width": .number(20),
            "height": .number(10),
            "scale": .number(2)
        ])
        try passage.layerChannels.tell(page, on: Channels.ShellSurface.size, size)
        try await until { told != nil }
        let shown = try #require(told)
        guard case let .number(number)? = shown["context"], let context = UInt32(exactly: number) else {
            Issue.record("no context told: \(shown)")
            return
        }
        layers.shown(7, context: context)
        let layer = CALayer()
        layer.frame = CGRect(x: 0, y: 0, width: 20, height: 10)
        layers.show(7, on: layer)
        let colour: [UInt8] = [0x20, 0x40, 0xC0, 0xFF]
        var pixel: [UInt8] = []
        for _ in 0..<300 where !Self.near(pixel, colour) {
            let picture = layers.picture(of: 7, size: CGSize(width: 20, height: 10), scale: 2)
            pixel = picture.map { pixels(of: $0, x: 17, y: 5) } ?? []
            try await Task.sleep(for: .milliseconds(10))
        }
        try await sut.quit("s")

        // Then
        #expect(shown["carrier"] == .string("layer"))
        #expect(layers.frames.surface(of: 7) == nil)
        let host = try #require(layer.sublayers?.first)
        #expect(NSStringFromClass(type(of: host)) == "CALayerHost")
        #expect((host.value(forKey: "contextId") as? NSNumber)?.uint32Value == context)
        #expect(Self.near(pixel, colour), "\(pixel)")
        withExtendedLifetime((records, setup)) {}
        await sut.end()
        await layered.endAll()
    }

    // MARK: - Private
    private static func near(_ pixel: [UInt8], _ colour: [UInt8]) -> Bool {
        pixel.count == 4 && zip(pixel, colour).allSatisfy { abs(Int($0) - Int($1)) <= 2 }
    }

    // The BGRA bytes of `image` at `x`, `y`.
    private func pixels(of image: CGImage, x: Int, y: Int) -> [UInt8] {
        guard let data = image.dataProvider?.data as Data? else { return [] }
        let offset = y * image.bytesPerRow + x * 4
        return Array(data[offset..<offset + 4])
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
            permissions: [MainProcess.permission] + Self.machinePermissions + WebPages.permissions,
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
