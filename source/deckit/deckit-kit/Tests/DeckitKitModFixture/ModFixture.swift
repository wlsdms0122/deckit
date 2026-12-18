//
//  ModFixture.swift
//  DeckitKitModFixture
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Foundation
import SwiftUI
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
// id in the record `window` (windows), or a window `main` that shows a SwiftUI view of `colour` (frames), or two panels
// as it attaches, one under the anchor `slot` of `o` that does not activate, the other at `top-right`, toggled twice
// and resized to 320 by 200, the events the placed one hears kept in the record `events` in order and its id in `panel`
// (panels), or it watches the seats, counting each change in the record `changes`, keeps whether it follows the seat
// `b` in `followed` and the ids of who sits in `seats` (seats), or it watches the apps, counting each change in
// `changes`, opens and quits the app `b`, and keeps the ids `list` answers in `apps`, those `recent` answers in
// `recent` and the icon of `b` in `icon` (apps).
final class ModFixture: NativeMod {
    // MARK: - Property
    // The colour the frames mode shows, whose BGRA bytes are 0x20, 0x40, 0xC0, 0xFF.
    static let colour = Color(.sRGB, red: 0xC0 / 255, green: 0x40 / 255, blue: 0x20 / 255, opacity: 1)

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
        switch mode {
        case "windows", "frames":
            let content: WindowContent = mode == "frames" ? .view(AnyView(Self.colour)) : .appKit(NSView())
            let options = WindowOptions(name: "main", title: "Main", content: content)
            let window = try await shell.windows.open(options)
            let records = deckit.storage.records
            var events: [Value] = []
            var written: Task<Void, Never>?
            window.onEvent = { event in
                events.append(.string(String(describing: event)))
                let kept = events
                let before = written
                written = Task {
                    await before?.value
                    try? await records.set("events", .array(kept))
                }
            }
            try await records.set("window", .number(Double(window.id)))

        case "panels":
            try await panels(shell, deckit)

        case "seats":
            try await seats(shell, deckit)

        case "apps":
            try await apps(shell, deckit)

        case "spaces":
            try await spaces(shell, deckit)

        default:
            break
        }
    }

    override func stop() async {
        FileHandle.standardError.write(Data("stopped\n".utf8))
    }

    // MARK: - Private
    private func panels(_ shell: ShellHandle, _ deckit: DeckitHandle) async throws {
        let records = deckit.storage.records
        let anchored = WindowOptions(
            name: "anchored",
            level: "panel",
            anchor: WindowAnchor(mod: "o", id: "slot"),
            activates: false,
            content: .appKit(NSView())
        )
        let placed = WindowOptions(name: "placed", level: "panel", place: "top-right", content: .appKit(NSView()))
        _ = try await shell.windows.open(anchored)
        let window = try await shell.windows.open(placed)
        var events: [Value] = []
        var written: Task<Void, Never>?
        window.onEvent = { event in
            events.append(.string(String(describing: event)))
            let kept = events
            let before = written
            written = Task {
                await before?.value
                try? await records.set("events", .array(kept))
            }
        }
        try window.toggle()
        try window.toggle()
        try window.resize(width: 320, height: 200)
        try await records.set("panel", .number(Double(window.id)))
    }

    private func seats(_ shell: ShellHandle, _ deckit: DeckitHandle) async throws {
        let records = deckit.storage.records
        var changes = 0
        try await shell.seats.watch {
            changes += 1
            let kept = changes
            Task { try? await records.set("changes", .number(Double(kept))) }
        }
        try await records.set("followed", .bool(try await shell.seats.follow("b")))
        try await records.set("seats", .array(try await shell.seats.list().map { .string($0.id) }))
    }

    private func apps(_ shell: ShellHandle, _ deckit: DeckitHandle) async throws {
        let records = deckit.storage.records
        var changes = 0
        try await shell.mods.onChange {
            changes += 1
            let kept = changes
            Task { try? await records.set("changes", .number(Double(kept))) }
        }
        try await shell.mods.open("b")
        try await shell.mods.quit("b")
        try await records.set("icon", .string(try await shell.mods.icon("b")))
        try await records.set("active", .bool(try await shell.active()))
        try await records.set("recent", .array(try await shell.mods.recent().map { .string($0) }))
        try await records.set("apps", .array(try await shell.mods.list().map { .string($0.id) }))
    }

    private func spaces(_ shell: ShellHandle, _ deckit: DeckitHandle) async throws {
        let records = deckit.storage.records
        var changes = 0
        try await shell.spaces.onChange {
            changes += 1
            let kept = changes
            Task { try? await records.set("changes", .number(Double(kept))) }
        }
        try await shell.spaces.add("Three")
        try await shell.spaces.rename("b", "Two")
        try await shell.spaces.setBackground("b", nil)
        try await shell.spaces.reorder(["b", "a"])
        try await shell.spaces.moveWindow(4, "b")
        try await shell.spaces.go("b")
        try await shell.spaces.remove("b")
        let size = try await shell.spaces.size()
        try await records.set("size", .array([.number(size.width), .number(size.height)]))
        let spaces = try await shell.spaces.list()
        try await records.set("windows", .array(spaces.flatMap(\.windows).map { .number(Double($0.id)) }))
        try await records.set("spaces", .array(spaces.map { .string("\($0.id) \($0.name) \($0.seats)") }))
    }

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
