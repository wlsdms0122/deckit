//
//  ModFixture.swift
//  DeckitKitModFixture
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import DeckitKit

// A native mod for the tests of a native run, as its first argument says: it starts and stops (runs), its start
// throws (refuses), it starts, then exits (crash), or it counts its starts in a record, hears its own `said` and keeps
// what it heard in a record, and says `said` once started (handle), or it exports `make`, which answers a function
// that says `made` and answers "made", and keeps in a record what it reached of `w` (connects), or it counts its
// starts in a value and keeps the count in a record (values), or it asks the machine through each member and keeps
// what each answered, or the kind it was refused with, in the record `machine`, and a press in `pressed` (machine),
// or it calls its web session `main` on the address its second argument names and its downloads, keeping what each
// answered, or the kind it was refused with, in the record `web`, or "none" where it has no `web`, and a download it
// is told of in `told` (web), or, where the shell is stacked, it opens the window `main` as it attaches and keeps its
// id in the record `window` (windows), and fills its surface with `colour` at each size (frames).
final class ModFixture: NativeMod {
    // MARK: - Property
    // The BGRA bytes of the colour the frames mode fills with.
    static let colour: [UInt8] = [0x20, 0x40, 0xC0, 0xFF]

    private let mode = CommandLine.arguments.dropFirst().first ?? "runs"
    private var heard: Off?

    // MARK: - Initializer
    required init() {
        super.init()
    }

    // MARK: - Public
    override func start(_ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        switch mode {
        case "refuses":
            throw Refused()

        case "crash":
            Task {
                try await Task.sleep(for: .milliseconds(300))
                exit(3)
            }

        case "handle":
            let records = deckit.storage.records
            if case let .number(count)? = try await records.get("count", .number(0)) {
                try await records.set("count", .number(count + 1))
            }
            heard = try deckit.events.on("\(deckit.id):said") { args in
                Task { try? await records.set("heard", .array(args)) }
            }
            Task {
                try await Task.sleep(for: .milliseconds(200))
                try await deckit.events.emit("said", [.string("hi")])
            }

        case "connects":
            deckit.exports.register(connect: { _ in
                .object(["make": .function(Function { _ in
                    .function(Function { _ in
                        try await deckit.events.emit("made")
                        return .string("made")
                    })
                })])
            })
            let records = deckit.storage.records
            let dependencies = deckit.dependencies
            Task { try await records.set("reached", try await dependencies.reach("w")) }

        case "values":
            let values = deckit.storage.values
            if case let .number(count)? = try values.get("count", .number(0)) {
                try values.set("count", .number(count + 1))
                try await deckit.storage.records.set("count", .number(count + 1))
            }

        case "machine":
            let records = deckit.storage.records
            Task {
                let file = deckit.fileURL("/a b/c#d")
                var kept: [String: Value] = ["file": .string(file), "path": .string(deckit.filePath(file))]
                kept["write"] = await attempt { try await deckit.clipboard.writeText("copied") }
                kept["read"] = await attempt { .string(try await deckit.clipboard.readText()) }
                kept["web"] = await attempt { try await deckit.openExternal("https://Example.com") }
                kept["open"] = await attempt { try await deckit.openExternal(file, activates: false) }
                kept["list"] = await attempt { try await deckit.mods.list() }
                kept["onChange"] = await attempt { _ = try deckit.mods.onChange {} }
                kept["contributions"] = await attempt {
                    .number(Double(try await deckit.exports.contributions("x").count))
                }
                kept["empty"] = await attempt { _ = try await deckit.notifications.show() }
                kept["show"] = await attempt {
                    let shown = try await deckit.notifications.show(title: "t", body: "b")
                    _ = shown.onPress { Task { try await records.set("pressed", .bool(true)) } }
                    return .bool(shown.shown)
                }
                try await records.set("machine", .object(kept))
            }

        case "web":
            let records = deckit.storage.records
            guard let web = frameworks.web else {
                Task { try await records.set("web", .string("none")) }
                return
            }
            let address = CommandLine.arguments.dropFirst(2).first ?? ""
            heard = try web.downloads.onChange { download in
                Task { try? await records.set("told", download) }
            }
            Task {
                let session = try web.session("main")
                let echo = { Self.body(try await session.fetch("\(address)/echo", headers: [("x-asked", "yes")])) }
                var kept: [String: Value] = ["same": .bool(try web.session("main") === session)]
                kept["misnamed"] = await attempt { _ = try web.session("Main") }
                kept["set"] = await attempt { Self.field(try await session.fetch("\(address)/set"), "status") }
                kept["echo"] = await attempt { try await echo() }
                kept["trust"] = await attempt { try await session.trust([(host: "127.0.0.1", fingerprint: "ab")]) }
                kept["allow"] = await attempt {
                    try await session.allow([(address, "notifications"), (address, "microphone")])
                }
                kept["revoke"] = await attempt { try await session.revoke([(address, "microphone")]) }
                kept["clear"] = await attempt { try await session.clear() }
                kept["cleared"] = await attempt { try await echo() }
                kept["list"] = await attempt { try await web.downloads.list() }
                kept["remove"] = await attempt { .bool(try await web.downloads.remove("d")) }
                try await records.set("web", .object(kept))
            }

        default:
            break
        }
    }

    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        guard mode == "windows" || mode == "frames" else { return }
        let options = WindowOptions(name: "main", title: "Main", content: .appKit(NSView()))
        let window = try await shell.windows.open(options)
        if mode == "frames" {
            window.onSize = { [weak window] in
                Task {
                    for _ in 0..<50 {
                        guard let window, (try? window.fill(Self.colour)) != true else { return }
                        try await Task.sleep(for: .milliseconds(20))
                    }
                    FileHandle.standardError.write(Data("not filled\n".utf8))
                }
            }
        }
        try await deckit.storage.records.set("window", .number(Double(window.id)))
    }

    override func stop() async {
        FileHandle.standardError.write(Data("stopped\n".utf8))
    }

    // MARK: - Private
    // What `body` answered, or the kind of its refusal.
    private func attempt(_ body: () async throws -> Value) async -> Value {
        do {
            return try await body()
        } catch {
            return .string((error as? DeckitError)?.kind ?? "\(error)")
        }
    }

    private func attempt(_ body: () async throws -> Void) async -> Value {
        await attempt {
            try await body()

            return .null
        }
    }

    // The text of a fetch's answer's body.
    private static func body(_ answer: Value) -> Value {
        guard case let .string(base64) = field(answer, "body"), let data = Data(base64Encoded: base64) else {
            return .null
        }
        return .string(String(decoding: data, as: UTF8.self))
    }

    private static func field(_ value: Value, _ name: String) -> Value {
        guard case let .object(members) = value else { return .null }
        return members[name] ?? .null
    }
}
