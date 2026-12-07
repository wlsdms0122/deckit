//
//  NativeModuleTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Testing
import os
import Deck
import DeckitWire
import DeckitNative

// The fixture module driven over a `NativeProcess` through the exchanges the JS binding's tests share: each line the
// app writes is sent, and each the module writes is heard in order. Each test ends the process it starts.
@Suite("NativeModule", .timeLimit(.minutes(1)))
struct NativeModuleTests {
    // What the app heard of the module.
    private final class Heard: Sendable {
        // MARK: - Property
        private let state = OSAllocatedUnfairLock<(envelopes: [Envelope], log: [String], ended: Bool)>(
            initialState: ([], [], false)
        )

        var envelopes: [Envelope] { state.withLock { $0.envelopes } }
        var log: [String] { state.withLock { $0.log } }
        var ended: Bool { state.withLock { $0.ended } }

        // MARK: - Initializer
        // MARK: - Public
        func start() throws -> NativeProcess {
            try NativeProcess(
                executable: NativeModuleTests.fixture.path,
                environment: [:],
                name: "fixture",
                limit: 1 << 20,
                log: { _, line in self.state.withLock { $0.log.append(line) } },
                heard: { envelope in self.state.withLock { $0.envelopes.append(envelope) } },
                ended: { self.state.withLock { $0.ended = true } }
            )
        }

        // MARK: - Private
    }

    private struct Unexpected: Error {}

    // MARK: - Property
    private static let exchanges = Bundle.module.url(forResource: "Exchange", withExtension: nil)!
    // The fixture's executable, built beside the tests' bundle.
    private static let fixture = Bundle(for: Heard.self).bundleURL.deletingLastPathComponent().appendingPathComponent(
        "DeckitKitFixture"
    )

    private let heard = Heard()

    // MARK: - Initializer
    // MARK: - Test
    @Test("the module speaks each exchange's lines", arguments: ["answer", "emit", "fail", "page", "block", "dispose"])
    func exchange(_ name: String) async throws {
        // Given
        let sut = try heard.start()
        defer { sut.end(grace: .zero) }

        // When
        try await walk(name, sut)

        // Then
        let logged = ["block": "the main thread is blocked past", "dispose": "disposed"][name]
        if let logged { try await until { self.heard.log.contains { $0.hasPrefix(logged) } } }
    }

    @Test("a module ends itself at the end of its stream")
    func endsWithItsStream() async throws {
        // Given
        let sut = try heard.start()
        defer { sut.end(grace: .zero) }
        try await walk("answer", sut)

        // When
        sut.close()

        // Then
        #expect(await sut.exited() == 0)
    }

    @Test("a module started without a connection says so and exits")
    func withoutConnection() async throws {
        // Given
        let sut = Process()
        sut.executableURL = Self.fixture
        sut.environment = [:]
        let err = Pipe()
        sut.standardError = err

        // When
        try sut.run()
        let said = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        sut.waitUntilExit()

        // Then
        #expect(sut.terminationStatus == 1)
        #expect(said.hasPrefix("no connection to the app"))
    }

    // MARK: - Private
    // Sends each line of the exchange the app writes, and waits for each the module writes, in order.
    private func walk(_ name: String, _ process: NativeProcess) async throws {
        let text = try String(contentsOf: Self.exchanges.appendingPathComponent("\(name).jsonl"), encoding: .utf8)
        var expected = 0
        for line in text.split(separator: "\n") {
            guard case let .object(step) = try JSONValue(data: Data(line.utf8)) else { throw Unexpected() }
            if let app = step["app"] {
                try process.send(try Envelope(json: app))
            } else if let module = step["module"] {
                expected += 1
                let count = expected
                try await until { self.heard.envelopes.count >= count }
                #expect(heard.envelopes[expected - 1] == (try Envelope(json: module)))
            }
        }
        #expect(heard.envelopes.count == expected)
    }
}

// Waits until `condition` holds, looking every 10 ms for 10 s.
private func until(_ condition: @Sendable () -> Bool) async throws {
    for _ in 0..<1000 {
        if condition() { return }
        try await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("timed out")
    throw CancellationError()
}
