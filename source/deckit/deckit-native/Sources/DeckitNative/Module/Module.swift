//
//  Module.swift
//  DeckitNative
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// A module's process as the app speaks to it (ModuleChannel): what the app asks is answered under its id, and what
// is left unanswered as its stream ends is refused ENDED. What it emits goes to `emit`, what it asks of its mod's page
// to `page`, and the end of its stream to `ended`, on the main actor in the order it came.
@MainActor
final class Module {
    // MARK: - Property
    let id: pid_t
    private let process: NativeProcess
    private var asked: [Int: CheckedContinuation<JSONValue, any Error>] = [:]
    private var next = 0
    private var over = false

    // MARK: - Initializer
    init(
        executable: String,
        name: String,
        log: @escaping @Sendable (_ name: String, _ line: String) -> Void,
        emit: @escaping @MainActor (_ name: String, _ args: [JSONValue]) -> Void,
        page: @escaping @MainActor (_ member: String, _ args: [JSONValue]) async throws -> JSONValue,
        ended: @escaping @MainActor () -> Void
    ) throws {
        let relay = Relay()
        process = try NativeProcess(
            executable: executable,
            environment: ProcessInfo.processInfo.environment,
            name: name,
            limit: 16 << 20,
            log: log,
            heard: { envelope in DispatchQueue.main.async { MainActor.assumeIsolated { relay.heard?(envelope) } } },
            ended: { DispatchQueue.main.async { MainActor.assumeIsolated { relay.ended?() } } }
        )
        id = process.id
        relay.heard = { [weak self] envelope in self?.heard(envelope, emit: emit, page: page) }
        relay.ended = { [weak self] in
            self?.streamEnded()
            ended()
        }
    }

    // MARK: - Public
    // What the module answers on `channel`, or its refusal.
    func ask(_ channel: String, _ body: JSONValue) async throws -> JSONValue {
        guard !over else { throw Self.ended }
        next += 1
        let id = next

        return try await withCheckedThrowingContinuation { continuation in
            asked[id] = continuation
            do {
                try process.send(.ask(id: id, channel: channel, body: body))
            } catch {
                asked[id] = nil
                continuation.resume(throwing: error)
            }
        }
    }

    // Its stream closed and its group ended, `SIGKILL` after `grace`; returns once it has been reaped.
    func end(grace: Duration) async {
        process.close()
        process.end(grace: grace)
        _ = await process.exited()
    }

    // MARK: - Private
    private static var ended: CallError { CallError("the module has ended", kind: "ENDED") }

    private func heard(
        _ envelope: Envelope,
        emit: @MainActor (String, [JSONValue]) -> Void,
        page: @escaping @MainActor (String, [JSONValue]) async throws -> JSONValue
    ) {
        switch envelope {
        case let .answer(id, value):
            asked.removeValue(forKey: id)?.resume(returning: value)

        case let .failure(id, error):
            let members = Self.members(error)
            asked.removeValue(forKey: id)?.resume(throwing: CallError(
                Self.text(members["message"]) ?? "failed",
                kind: Self.text(members["kind"])
            ))

        case let .tell(channel, body):
            guard channel == ModuleChannel.emit else { return }
            let members = Self.members(body)
            emit(Self.text(members["name"]) ?? "", Self.items(members["args"]))

        case let .ask(id, channel, body):
            Task {
                let members = Self.members(body)
                let answer: Envelope
                do {
                    guard channel == ModuleChannel.page else {
                        throw CallError("the app answers nothing on \(channel)")
                    }
                    let value = try await page(Self.text(members["member"]) ?? "", Self.items(members["args"]))
                    answer = .answer(id: id, value: value)
                } catch {
                    let refusal = CallError(error)
                    answer = .failure(id: id, error: .object([
                        "message": .string(refusal.message),
                        "kind": refusal.kind.map(JSONValue.string) ?? .null
                    ]))
                }
                try? process.send(answer)
            }
        }
    }

    private func streamEnded() {
        over = true
        let waiting = asked
        asked = [:]
        for continuation in waiting.values { continuation.resume(throwing: Self.ended) }
    }

    private static func members(_ value: JSONValue) -> [JSONName: JSONValue] {
        guard case let .object(members) = value else { return [:] }
        return members
    }

    private static func items(_ value: JSONValue?) -> [JSONValue] {
        guard case let .array(items) = value else { return [] }
        return items
    }

    private static func text(_ value: JSONValue?) -> String? {
        guard case let .string(text) = value else { return nil }
        return text
    }
}

// What the process's threads hand on, set once the module that hears it is made.
@MainActor
private final class Relay: Sendable {
    var heard: ((Envelope) -> Void)?
    var ended: (() -> Void)?
}
