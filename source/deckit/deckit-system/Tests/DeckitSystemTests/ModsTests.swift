//
//  ModsTests.swift
//  DeckitSystemTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import Deck
import Deckit
import DeckitWire
@testable import DeckitSystem

// deckit.mods over the real core, asked by the page of `s`, a system mod granted deckit.mods providing `x/api` 1,
// running: `p`, shipped, granted nothing and using `x/api` 2, and `r`, read in place with no main.js, refused. The
// layers stacked are `main`, keeping nothing, `web`, keeping something of `p`, and `shell`, keeping nothing.
@MainActor
@Suite("Mods", .serialized)
final class ModsTests {
    // MARK: - Property
    private let root = FileManager.default.temporaryDirectory.appending(path: "mods-tests-\(UUID().uuidString)")
    private let core = Core()
    private let identity = Identity()
    private let maker = FakeMaker()
    private let storage = FakeStorage()
    private let requests = Requests()
    private let log: Log
    private let passage: Passage
    private let runner: Runner
    private let setup: Setup
    private var sut: Mods?
    // Each request told, as `from>to`.
    private var told: [String] = []
    // Each erase a layer was asked, as `layer:id`; a layer named in `failing` throws instead, once.
    private var erased: [String] = []
    private var failing: Set<String> = []

    init() {
        log = Log(folder: root.appending(path: "logs"), name: "test")
        passage = Passage(identity: identity, log: log)
        runner = Runner(
            core: core,
            passage: passage,
            identity: identity,
            maker: maker,
            timeout: RunTimeout(launch: 20, end: 5),
            log: log
        )
        setup = Setup(passage: passage, identity: identity)
    }

    // MARK: - Test
    @Test("each mod is listed with where it is and whether it is a system mod, one refused with its refusal at read")
    func list() async throws {
        // Given
        let s = try await started()

        // When
        let listed = await s.ask("deckit-shell:mods-list")

        // Then
        let entries = try #require(listed.members?["value"]?.items)
        let byId = entries.reduce(into: [String: [JSONName: JSONValue]]()) { all, entry in
            all[entry.members?["id"]?.text ?? ""] = entry.members
        }
        #expect(byId.keys.sorted() == ["p", "r", "s"])
        #expect(byId["s"]?["system"] == .bool(true) && byId["p"]?["system"] == .bool(false))
        #expect(byId["s"]?["installed"] == .bool(true) && byId["s"]?["shipped"] == .bool(true))
        #expect(byId["p"]?["mod"]?.members?["id"] == .string("p") && byId["p"]?["refusal"] == nil)
        let refusal = try #require(byId["r"]?["refusal"]?.members)
        #expect(refusal["stage"] == .string("read") && refusal["kind"] == .string("NOT_LOADABLE"))
        #expect(byId["r"]?["mod"] == nil && byId["r"]?["installed"] == .bool(false))
    }

    @Test("a run of each mod that loads is answered, one with no run since the start not running")
    func runs() async throws {
        // Given
        let s = try await started()

        // When
        let runs = await s.ask("deckit-shell:mods-runs")

        // Then
        let entries = try #require(runs.members?["value"]?.items)
        let p = entries.first { entry in entry.members?["id"] == .string("p") }
        let ran = try #require(entries.first { entry in entry.members?["id"] == .string("s") }?.members)
        #expect(entries.count == 2)
        #expect(p == .object([
            "id": .string("p"),
            "state": .string("notRunning"),
            "problem": .null,
            "failed": .bool(false),
            "launchedAt": .null,
            "summary": .null
        ]))
        #expect(ran["state"] == .string("running") && ran["summary"] == .object([:]))
        #expect((ran["launchedAt"]?.number ?? 0) > 0 && ran["refusal"] == nil)
    }

    @Test("each interface is answered as the catalog read it, with each mod that uses it")
    func interfaces() async throws {
        // Given
        let s = try await started()

        // When
        let interfaces = await s.ask("deckit-shell:mods-interfaces")

        // Then
        let entries = try #require(interfaces.members?["value"]?.items)
        let queue = try #require(entries.first?.members)
        #expect(entries.count == 1 && queue["interface"] == .string("x/api") && queue["owner"] == .string("s"))
        let clients = try #require(queue["clients"]?.items)
        #expect(clients.count == 1)
        #expect(clients.first?.members?["id"] == .string("p") && clients.first?.members?["major"] == .number(2))
        #expect(clients.first?.members?["problem"]?.text?.contains("reaches no one") == true)
    }

    @Test("a launch a mod asks is made in its name and told as its request; one refused is answered its stage and kind")
    func launch() async throws {
        // Given
        let s = try await started()

        // When
        let launched = await s.ask("deckit-shell:mods-launch", .object(["id": .string("p")]))
        let refused = await s.ask("deckit-shell:mods-launch", .object(["id": .string("r")]))
        let relaunched = await s.ask("deckit-shell:mods-relaunch", .object(["id": .string("p")]))
        let quit = await s.ask("deckit-shell:mods-quit", .object(["id": .string("p")]))

        // Then
        #expect(launched == .object(["value": .null]))
        #expect(relaunched == .object(["value": .null]) && quit == .object(["value": .null]))
        #expect(told == ["s>p", "s>r", "s>p"])
        #expect(runner.runOf("p")?.number == 2 && runner.runOf("p")?.state == .notRunning)
        let error = try #require(refused.members?["error"]?.members)
        #expect(error["kind"] != .null && error["stage"] != .null)
    }

    @Test("a mod without deckit.mods is refused NOT_PERMITTED, and a page that runs no mod REFUSED")
    func permission() async throws {
        // Given
        _ = try await started()
        try await runner.launch("p")
        let p = try #require(maker.pages["p"]?.last)
        let other = FakePage()
        other.listener = passage
        identity.add(other, name: "other")

        // When
        let unpermitted = await p.ask("deckit-shell:mods-list")
        let none = await other.ask("deckit-shell:mods-runs")

        // Then
        #expect(unpermitted.members?["error"]?.members?["kind"] == .string("NOT_PERMITTED"))
        #expect(none.members?["error"]?.members?["kind"] == .string("REFUSED"))
    }

    @Test("a page that watches is told mods-changed as a run moves and as the catalog is read again")
    func watch() async throws {
        // Given
        let s = try await started()
        s.tell("deckit-shell:mods-watch")
        s.tell("deckit-shell:mods-watch")

        // When
        try await runner.launch("p")
        let byRun = changes(s)
        let pinned = await s.ask("deckit-shell:mods-pin", .object(["interface": .string("x/api"), "mod": .null]))

        // Then
        #expect(byRun == 2)
        #expect(pinned == .object(["value": .null]))
        #expect(changes(s) == 3)
    }

    @Test("a dry run changes nothing; an install is read, reconciled and told, and answers its manifest")
    func install() async throws {
        // Given
        let s = try await started()
        var installed: [String] = []
        sut?.onInstalled { id in installed.append(id) }
        let folder = try write("q", in: "new")

        // When
        let dry = await s.ask("deckit-shell:mods-install", .object(["folder": .string(folder), "dryRun": .bool(true)]))
        let before = try await core.lastRead().map(\.manifest.id)
        let real = await s.ask(
            "deckit-shell:mods-install",
            .object(["folder": .string(folder), "dryRun": .bool(false)])
        )

        // Then
        #expect(dry.members?["value"]?.members?["id"] == .string("q"))
        #expect(dry.members?["value"]?.members?["replaces"] == .bool(false))
        #expect(!before.contains("q"))
        #expect(real.members?["value"]?.members?["id"] == .string("q"))
        #expect(try await core.lastRead().contains { mod in mod.manifest.id == "q" && mod.installed })
        #expect(installed == ["q"])
    }

    @Test("a mod removed with its data is erased by the core, its pages' storage and each layer that keeps something")
    func removeErases() async throws {
        // Given
        let s = try await started()
        var removed: [String] = []
        sut?.onRemoved { id in removed.append(id) }

        // When
        let answer = await s.ask("deckit-shell:mods-remove", .object(["id": .string("p"), "erase": .bool(true)]))

        // Then
        #expect(answer == .object(["value": .object(["erased": .bool(true)])]))
        #expect(removed == ["p"])
        #expect(erased == ["web:p", "shell:p"] && storage.cleared == ["p"])
        #expect(try await core.uncleared().isEmpty)
        #expect(try await !core.lastRead().contains { mod in mod.manifest.id == "p" && mod.installed })
    }

    @Test("an erase a layer fails is left to erase, and erased at the next start")
    func erasedAtStart() async throws {
        // Given
        let s = try await started()
        failing = ["web"]
        let answer = await s.ask("deckit-shell:mods-remove", .object(["id": .string("p"), "erase": .bool(true)]))
        let left = try await core.uncleared()

        // When
        await sut?.start()

        // Then
        #expect(answer.members?["error"] != nil)
        #expect(left == ["p"])
        #expect(erased == ["shell:p", "web:p", "shell:p"])
        #expect(try await core.uncleared().isEmpty)
    }

    @Test("what a mod has stored counts its pages' items and names each layer that keeps something, in stacked order")
    func usage() async throws {
        // Given
        let s = try await started()
        storage.counts["p"] = 3

        // When
        let usage = await s.ask("deckit-shell:mods-usage", .object(["id": .string("p")]))

        // Then
        let value = try #require(usage.members?["value"]?.members)
        #expect(value["values"] == .object(["count": .number(3)]))
        #expect(value["kept"] == .array([.string("web")]))
        #expect(value["data"] != nil && value["records"] != nil)
    }

    // MARK: - Private
    // The core with `s`, `p` and `r`, the mods read, the layers stacked, deckit.mods bound and `s` launched.
    private func started() async throws -> FakePage {
        let manages = "[permissions]\n\"deckit.mods\" = \"Manages the mods.\"\n"
            + "[interfaces]\nprovides = { \"x/api\" = [1] }\n"
        let s = try write("s", manages, in: "ship")
        let p = try write("p", "[interfaces]\nuses = { \"x/api\" = 2 }\n", in: "ship")
        let r = root.appending(path: "source/r")
        try FileManager.default.createDirectory(at: r, withIntermediateDirectories: true)
        let manifest = "id = \"r\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main.js\"\n"
        try Data(manifest.utf8).write(to: r.appending(path: "manifest.toml"))
        _ = try await core.initialize(
            home: root.appending(path: "home", directoryHint: .isDirectory),
            ship: [
                ShippedMod(folder: URL(filePath: s, directoryHint: .isDirectory), system: true),
                ShippedMod(folder: URL(filePath: p, directoryHint: .isDirectory), system: false)
            ],
            sources: [root.appending(path: "source", directoryHint: .isDirectory)],
            api: try #require(Version("1.0.0")),
            permissions: [],
            fields: []
        )
        _ = try await core.installShipped()
        _ = try await core.readCatalog()
        for name in ["main", "web", "shell"] {
            let keeps = name == "main" ? nil : Layer.Keeps(
                kept: { id in name == "web" && id == "p" },
                erase: { [weak self] id in
                    guard let self else { return }
                    if failing.remove(name) != nil { throw CallError("\(name) failed") }
                    erased.append("\(name):\(id)")
                }
            )
            setup.stack(Layer(name: name, keeps: keeps))
        }
        sut = Mods(
            core: core,
            passage: passage,
            identity: identity,
            runner: runner,
            requests: requests,
            setup: setup,
            storage: storage,
            log: log
        )
        _ = requests.onRequest { [weak self] request in self?.told.append("\(request.from)>\(request.to)") }
        try await runner.launch("s")

        return try #require(maker.pages["s"]?.last)
    }

    // The mod `id` in `place` under the root, its manifest ending in `rest`; answers its folder's path.
    @discardableResult
    private func write(_ id: String, _ rest: String = "", in place: String) throws -> String {
        let folder = root.appending(path: place).appending(path: id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let manifest = "id = \"\(id)\"\nversion = \"1.0.0\"\napi = \"1.0.0\"\nmain = \"main.js\"\n" + rest
        try Data(manifest.utf8).write(to: folder.appending(path: "manifest.toml"))
        try Data("// \(id)".utf8).write(to: folder.appending(path: "main.js"))

        return folder.path(percentEncoded: false)
    }

    // How many times the page was told mods-changed.
    private func changes(_ page: FakePage) -> Int {
        page.messages.filter { message in message.members?["channel"] == .string("deckit-shell:mods-changed") }.count
    }
}

// The pages' storage, kept in memory: `counts` by mod, and each mod cleared.
@MainActor
final class FakeStorage: PageStorage {
    var counts: [String: Int] = [:]
    private(set) var cleared: [String] = []

    func count(of mod: String) async throws -> Int {
        counts[mod] ?? 0
    }

    func clear(of mod: String) async throws {
        cleared.append(mod)
    }

    func value(of mod: String, key: String) async throws -> String? {
        nil
    }

    func setValue(of mod: String, key: String, text: String?) async throws {}
}
