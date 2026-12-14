//
//  Runs.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import Deck
import DeckitKit

// The runs dispatched from here, each followed to its end over forge's stream, whatever configuration comes after.
// `changed(run)` hears each change until `stop()`, which ends the following. Ended runs are still answered by id, the
// oldest let go past `kept`.
@MainActor
final class Runs {
    // MARK: - Property
    private let changed: (Value) -> Void
    private let acceptWithin: Duration
    private let kept = 100
    private var runs: [String: Run] = [:]
    private var order: [String] = []
    private var streams: [ObjectIdentifier: RunStream] = [:]
    private var stopped = false

    // MARK: - Initializer
    init(acceptWithin: Duration = .seconds(15), changed: @escaping (Value) -> Void) {
        self.acceptWithin = acceptWithin
        self.changed = changed
    }

    // MARK: - Public
    func run(_ id: String) -> Value {
        runs[id]?.value ?? .null
    }

    // Follows `stream`, `forge workflow dispatch --stream`, and answers forge's acceptance, `{ run_id, path, status }`.
    // Throws what forge said when it took no run, with its exit status, or when it took none in `acceptWithin`; a run
    // taken goes on as long as it runs.
    func follow(_ instance: String, _ stream: RunStream) async throws -> Value {
        let key = ObjectIdentifier(stream)
        streams[key] = stream
        return try await withCheckedThrowingContinuation { continuation in
            var answer: CheckedContinuation<Value, any Error>? = continuation
            var id: String?
            let late = Task { @MainActor [weak stream, acceptWithin] in
                try await Task.sleep(for: acceptWithin)
                answer?.resume(throwing: ModuleError("forge took no run in \(acceptWithin.components.seconds)s"))
                answer = nil
                stream?.end()
            }
            stream.start(
                line: { [weak self] line in
                    guard let self else { return }
                    if let taken = id {
                        take(line, taken)
                    } else if let accepted = accept(line, instance) {
                        id = accepted.member("run_id")?.string
                        late.cancel()
                        answer?.resume(returning: accepted)
                        answer = nil
                    }
                },
                ended: { [weak self] said, status in
                    late.cancel()
                    self?.streams[key] = nil
                    if let taken = id {
                        self?.unfollowed(taken)
                    } else {
                        let line = said.split(separator: "\n").first.map(String.init) ?? "forge took no run"
                        answer?.resume(throwing: CommandFailure.failed(line: line, status: status))
                        answer = nil
                    }
                },
                failed: { error in
                    late.cancel()
                    answer?.resume(throwing: error)
                    answer = nil
                }
            )
        }
    }

    func stop() {
        stopped = true
        for stream in streams.values {
            stream.end()
        }
    }

    // MARK: - Private
    private func accept(_ line: String, _ instance: String) -> Value? {
        let message = Self.parsed(line)
        guard let result = message?.member("result"), let id = result.member("run_id")?.string else { return nil }
        let path = result.member("path") ?? .null
        runs[id] = Run(id: id, path: path, instance: instance)
        order.append(id)
        report(id)
        return .object(["run_id": .string(id), "path": path, "status": .string("running")])
    }

    private func take(_ line: String, _ id: String) {
        guard let message = Self.parsed(line), runs[id]?.running == true else { return }
        if message.member("kind")?.string == "workflow.result" {
            end(id, message.member("result") ?? .object([:]))
        } else if message.member("event")?.string == "step.started", message.member("run_id")?.string == id {
            runs[id]?.step = message.member("step") ?? .null
            report(id)
        }
    }

    private func unfollowed(_ id: String) {
        let error = Value.object([
            "type": .string("unfollowed"),
            "message": .string("forge stopped reporting the run")
        ])
        end(id, .object(["status": .string("failed"), "error": error]))
    }

    private func end(_ id: String, _ result: Value) {
        guard runs[id]?.running == true else { return }
        runs[id]?.end(result)
        report(id)
        var over = runs.values.filter { !$0.running }.count - kept
        for each in order where over > 0 && runs[each]?.running == false {
            runs[each] = nil
            over -= 1
        }
        order.removeAll { runs[$0] == nil }
    }

    private func report(_ id: String) {
        guard !stopped, let run = runs[id] else { return }
        changed(run.value)
    }

    private static func parsed(_ line: String) -> Value? {
        guard let json = try? JSONValue(data: Data(line.utf8)) else { return nil }
        return Value(json)
    }
}
