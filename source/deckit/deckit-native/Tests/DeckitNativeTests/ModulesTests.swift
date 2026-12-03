//
//  ModulesTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import os
import Deck
import DeckitSystem
@testable import DeckitNative

// The modules of mods' runs, each the fixture module copied into a mod's folder as native/Fixture and native/Other:
// started, called, heard, ended unasked and ended with their runs. Each test ends every process it starts.
@MainActor
@Suite("Modules", .serialized, .timeLimit(.minutes(1)))
struct ModulesTests {
    // What the modules told: each line logged under its module's name, each emit, each change.
    private final class Heard: Sendable {
        // MARK: - Property
        private let state = OSAllocatedUnfairLock<(log: [String], emitted: [String], changes: Int)>(
            initialState: ([], [], 0)
        )

        var log: [String] { state.withLock { $0.log } }
        var emitted: [String] { state.withLock { $0.emitted } }
        var changes: Int { state.withLock { $0.changes } }

        // MARK: - Initializer
        // MARK: - Public
        func logged(_ name: String, _ line: String) {
            state.withLock { $0.log.append("\(name): \(line)") }
        }

        func emitted(_ line: String) {
            state.withLock { $0.emitted.append(line) }
        }

        func changed() {
            state.withLock { $0.changes += 1 }
        }

        // MARK: - Private
    }

    // MARK: - Property
    // The fixture's executable, built beside the tests' bundle.
    private static let fixture = Bundle(for: Heard.self).bundleURL.deletingLastPathComponent().appendingPathComponent(
        "DeckitKitFixture"
    )

    private let root = FileManager.default.temporaryDirectory.appending(path: "modules-tests-\(UUID().uuidString)")
    private let heard = Heard()
    private let sut: Modules

    // MARK: - Initializer
    init() throws {
        let heard = heard
        sut = Modules(
            log: { name, line in heard.logged(name, line) },
            emit: { mod, path, name, args in heard.emitted("\(mod) \(path) \(name) \(args)") },
            page: { _, member, _ in
                guard member == "isClosed" else { throw CallError("no \(member)") }
                return .bool(true)
            }
        )
        _ = sut.onChange { heard.changed() }
        for id in ["a", "b"] {
            let native = root.appending(path: id).appending(path: "native")
            try FileManager.default.createDirectory(at: native, withIntermediateDirectories: true)
            for name in ["Fixture", "Other"] {
                try FileManager.default.copyItem(at: Self.fixture, to: native.appending(path: name))
            }
            try Data("id = \"\(id)\"\n".utf8).write(to: root.appending(path: id).appending(path: "manifest.toml"))
        }
    }

    // MARK: - Test
    @Test("a module starts once in a run and answers its calls")
    func startsOnceAndAnswers() async throws {
        // When
        let started = try await sut.start(owner("a"), path: "native/Fixture")
        let again = try await sut.start(owner("a"), path: "./native/../native/Fixture")
        let answer = try await sut.call("a", path: "native/Fixture", method: ["answer"], args: [.number(1)])
        let deep = try await sut.call("a", path: "native/Fixture", method: ["deep", "answer"], args: [])

        // Then
        #expect(started == again)
        #expect(started.members?["path"] == .string("native/Fixture"))
        #expect(started.members?["methods"]?.items?.contains(.array([.string("deep"), .string("answer")])) == true)
        #expect(sut.processes("a").count == 1)
        #expect(answer.members?["echo"] == .array([.number(1)]))
        #expect(answer.members?["id"] == .string("a"))
        #expect(answer.members?["data"] == .string(root.appending(path: "a-data").path(percentEncoded: false)))
        #expect(deep == .string("deep"))
        #expect(sut.statusOf("a") == .object(["running": .bool(true), "failure": .null]))

        await end(["a"])
    }

    @Test("what a module emits is heard, its asks of the page are answered, and its refusals keep their kind")
    func emitsAndAsks() async throws {
        // Given
        _ = try await sut.start(owner("a"), path: "native/Fixture")

        // When
        _ = try await sut.call("a", path: "native/Fixture", method: ["emit"], args: [])
        let closed = try await sut.call("a", path: "native/Fixture", method: ["closed"], args: [])
        let refused = await thrown { _ = try await sut.call("a", path: "native/Fixture", method: ["fail"], args: []) }
        let none = await thrown { _ = try await sut.call("a", path: "native/Fixture", method: ["none"], args: []) }

        // Then
        #expect(heard.emitted == ["a native/Fixture told \([JSONValue.string("a"), .number(1)])"])
        #expect(closed == .bool(true))
        #expect(refused?.kind != nil)
        #expect(none?.message == "native/Fixture has no method none")

        await end(["a"])
    }

    @Test("what is no executable in the mod's folder does not start, and says why")
    func refusesOutside() async throws {
        // When
        let outside = await thrown { _ = try await sut.start(owner("a"), path: "../b/native/Fixture") }
        let plain = await thrown { _ = try await sut.start(owner("a"), path: "manifest.toml") }
        let unstarted = await thrown {
            _ = try await sut.call("a", path: "native/Fixture", method: ["answer"], args: [])
        }

        // Then
        #expect(outside?.message == "../b/native/Fixture is no executable in the mod's folder")
        #expect(plain?.message == "manifest.toml is no executable in the mod's folder")
        #expect(unstarted?.kind == "NOT_STARTED")
        #expect(sut.statusOf("a").members?["running"] == .bool(false))
        #expect(sut.statusOf("a").members?["failure"]?.text?.contains("manifest.toml") == true)
        #expect(sut.processes("a").isEmpty)

        // When the mod's run launches again
        sut.launching("a")

        // Then
        #expect(sut.statusOf("a") == .object(["running": .bool(false), "failure": .null]))
    }

    @Test("a module's process ending unasked refuses its calls ENDED, tells, and the next start launches it again")
    func endedUnasked() async throws {
        // Given
        _ = try await sut.start(owner("a"), path: "native/Fixture")
        let first = try #require(sut.processes("a").first)
        let changes = heard.changes
        let sut = sut
        let blocked = Task {
            await thrown { _ = try await sut.call("a", path: "native/Fixture", method: ["block"], args: []) }
        }
        try await Task.sleep(for: .milliseconds(100))

        // When
        kill(first, SIGKILL)

        // Then
        #expect(await blocked.value?.kind == "ENDED")
        try await until { heard.changes > changes && sut.processes("a").isEmpty }
        #expect(sut.statusOf("a").members?["running"] == .bool(false))
        let unstarted = await thrown {
            _ = try await sut.call("a", path: "native/Fixture", method: ["answer"], args: [])
        }
        #expect(unstarted?.kind == "NOT_STARTED")

        // When
        _ = try await sut.start(owner("a"), path: "native/Fixture")

        // Then
        let second = try #require(sut.processes("a").first)
        #expect(second != first)
        let deep = try await sut.call("a", path: "native/Fixture", method: ["deep", "answer"], args: [])
        #expect(deep == .string("deep"))

        await end(["a"])
        #expect(gone(first))
    }

    @Test("a module whose dispose runs out of time is ended with its group all the same")
    func endOutOfTime() async throws {
        // Given
        _ = try await sut.start(owner("a"), path: "native/Fixture")
        let process = try #require(sut.processes("a").first)
        let sut = sut
        let blocked = Task {
            await thrown { _ = try await sut.call("a", path: "native/Fixture", method: ["block"], args: []) }
        }
        try await Task.sleep(for: .milliseconds(100))
        let clock = ContinuousClock()
        let start = clock.now

        // When
        sut.ended("a", within: .milliseconds(200))
        await sut.whenEnded()

        // Then
        #expect(clock.now - start < .milliseconds(1_200))
        #expect(gone(process))
        #expect(await blocked.value?.kind == "ENDED")
        #expect(!heard.log.contains { $0.hasSuffix("disposed") })
    }

    @Test("a run's end disposes each of its modules, the last started first, and every process is gone")
    func endsEveryModule() async throws {
        // Given
        _ = try await sut.start(owner("a"), path: "native/Fixture")
        _ = try await sut.start(owner("a"), path: "native/Other")
        _ = try await sut.start(owner("b"), path: "native/Fixture")
        let processes = sut.processes("a") + sut.processes("b")

        // When
        sut.ended("a", within: .seconds(2))
        sut.ended("b", within: .seconds(2))
        await sut.whenEnded()

        // Then
        #expect(processes.count == 3)
        #expect(processes.allSatisfy(gone))
        #expect(heard.log.filter { $0.hasPrefix("a ") && $0.hasSuffix("disposed") } == [
            "a native/Other: disposed",
            "a native/Fixture: disposed"
        ])
        #expect(heard.log.contains("b native/Fixture: disposed"))
        #expect(sut.statusOf("a").members?["running"] == .bool(false))
    }

    // MARK: - Private
    private func owner(_ id: String) -> Modules.Owner {
        Modules.Owner(id: id, folder: root.appending(path: id), data: root.appending(path: "\(id)-data"))
    }

    private func end(_ mods: [String]) async {
        for mod in mods { sut.ended(mod, within: .seconds(2)) }
        await sut.whenEnded()
    }
}

// Whether the process and its group are gone.
private func gone(_ process: pid_t) -> Bool {
    kill(process, 0) == -1 && kill(-process, 0) == -1 && errno == ESRCH
}

@MainActor
private func thrown(_ call: () async throws -> Void) async -> CallError? {
    do {
        try await call()
        return nil
    } catch {
        return CallError(error)
    }
}

// Waits until `condition` holds, looking every 10 ms for 10 s.
@MainActor
private func until(_ condition: () -> Bool) async throws {
    for _ in 0..<1_000 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("the condition did not hold in 10 s")
}

private extension JSONValue {
    var members: [JSONName: JSONValue]? {
        guard case let .object(members) = self else { return nil }
        return members
    }

    var items: [JSONValue]? {
        guard case let .array(items) = self else { return nil }
        return items
    }

    var text: String? {
        guard case let .string(text) = self else { return nil }
        return text
    }
}
