//
//  NativeProcessTests.swift
//  DeckitNativeTests
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Testing
import os
import Deck
import DeckitWire
@testable import DeckitNative

// A principal's process on the fixture, which each test ends.
@Suite("NativeProcess", .timeLimit(.minutes(1)))
struct NativeProcessTests {
    // What the app heard of a process.
    private final class Heard: Sendable {
        // MARK: - Property
        private let state = OSAllocatedUnfairLock<(envelopes: [Envelope], log: [String], ended: Int)>(
            initialState: ([], [], 0)
        )

        var envelopes: [Envelope] { state.withLock { $0.envelopes } }
        var log: [String] { state.withLock { $0.log } }
        var ended: Int { state.withLock { $0.ended } }

        // MARK: - Initializer
        // MARK: - Public
        func start(_ mode: String) throws -> NativeProcess {
            let fixture = try #require(Bundle.module.url(forResource: "fixture", withExtension: "sh"))
            return try NativeProcess(
                executable: "/bin/sh",
                arguments: [fixture.path, mode],
                environment: ["PATH": "/usr/bin:/bin"],
                name: "fixture",
                limit: 1024,
                log: { name, line in self.state.withLock { $0.log.append("\(name): \(line)") } },
                heard: { envelope in self.state.withLock { $0.envelopes.append(envelope) } },
                ended: { self.state.withLock { $0.ended += 1 } }
            )
        }

        // The body the fixture told it is ready with.
        func ready() async throws -> JSONValue {
            try await until { self.envelopes.first != nil }
            guard case .tell("ready", let body)? = envelopes.first else { throw Unexpected() }
            return body
        }

        // MARK: - Private
    }

    private struct Unexpected: Error {}

    // MARK: - Property
    private let heard = Heard()

    // MARK: - Initializer
    // MARK: - Test
    @Test("a line sent comes back from a process that echoes it")
    func echoed() async throws {
        // Given
        let sut = try heard.start("echo")
        defer { sut.end(grace: .zero) }
        _ = try await heard.ready()

        // When
        try sut.send(.tell(channel: "echo", body: .object(["text": .string("a b\\n")])))

        // Then
        try await until { self.heard.envelopes.count == 2 }
        #expect(heard.envelopes.last == .tell(channel: "echo", body: .object(["text": .string("a b\\n")])))
    }

    @Test("a process that exits by itself has its stream's end told once, its log heard, and is reaped")
    func exitsByItself() async throws {
        // Given
        let sut = try heard.start("exit")
        defer { sut.end(grace: .zero) }

        // When
        let status = await sut.exited()

        // Then
        try await until { self.heard.ended == 1 && self.heard.log.count == 2 }
        sut.close()
        try await Task.sleep(for: .milliseconds(100))
        #expect(status >> 8 & 0xFF == 7)
        #expect(heard.ended == 1)
        #expect(Set(heard.log) == ["fixture: to stdout", "fixture: to stderr"])
    }

    @Test("a process that ignores SIGTERM is killed after the grace")
    func hangingKilledAfterGrace() async throws {
        // Given
        let sut = try heard.start("hang")
        defer { sut.end(grace: .zero) }
        _ = try await heard.ready()

        // When
        let asked = ContinuousClock.now
        sut.end(grace: .milliseconds(500))
        let status = await sut.exited()

        // Then
        #expect(status & 0x7F == SIGKILL)
        #expect(ContinuousClock.now - asked >= .milliseconds(500))
        try await until { self.heard.ended == 1 }
    }

    @Test("a grandchild the process started is gone once its group ends")
    func grandchildEndsWithGroup() async throws {
        // Given
        let sut = try heard.start("grandchild")
        defer { sut.end(grace: .zero) }
        guard case let .number(grandchild) = try await heard.ready() else { throw Unexpected() }
        #expect(kill(pid_t(grandchild), 0) == 0)

        // When
        sut.end(grace: .seconds(2))
        _ = await sut.exited()

        // Then
        try await until { kill(pid_t(grandchild), 0) != 0 && errno == ESRCH }
    }

    @Test("the app's end closed makes the process read the end of its stream")
    func appEndClosed() async throws {
        // Given
        let sut = try heard.start("echo")
        defer { sut.end(grace: .zero) }
        _ = try await heard.ready()

        // When
        sut.close()
        let status = await sut.exited()

        // Then
        try await until { self.heard.ended == 1 && !self.heard.log.isEmpty }
        #expect(status == 0)
        #expect(heard.log == ["fixture: stream ended"])
    }

    @Test("the process is given its channel's descriptor by name, and not the app's own descriptors")
    func channelNamed() async throws {
        // Given
        // When
        let sut = try heard.start("descriptors")
        defer { sut.end(grace: .zero) }

        // Then
        let descriptors = try await heard.ready()
        #expect(descriptors == .string("3 0 1 2 3"))
        _ = await sut.exited()
    }
}

// Waits until `condition` holds, looking every 10 ms for 10 s.
private func until(_ condition: @Sendable () -> Bool) async throws {
    for _ in 0..<1000 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("the condition did not hold within 10 s")
}
