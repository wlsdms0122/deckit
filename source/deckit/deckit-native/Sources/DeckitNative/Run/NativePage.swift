//
//  NativePage.swift
//  DeckitNative
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// A native run's sandbox: the executable its mod's main names, a process standing for the page. Each load spawns it
// anew, the process before it ended; what main tells and asks goes over its connection as envelopes, and what the
// process tells and asks comes to the listener as a page's would, asked sync as its channel is answered. The
// connection is who it is. A process that ends, or whose stream ends, unasked is the page gone; a close, or a load
// again, ends its process and group, `SIGKILL` after `grace`. Each process gets a `frames` carrier of its own, named
// in the answer to `load`, whose port ends with it; where `layered` and its classes are found, the `layer` carrier
// over it.
@MainActor
final class NativePage: Page, FramesPage {
    // MARK: - Property
    weak var listener: (any PageListener)?
    private(set) var isGone = false
    let runsSource = false
    let laysContent = false
    private(set) var frames: Frames?
    private(set) var layers: Layers?
    var carrier: JSONValue? { layers?.carrier ?? frames?.carrier }

    private let executable: Result<String, CallError>
    private let name: String
    private let grace: Duration
    private let layered: Bool
    private let sync: (String) -> Bool
    private let spawned: (NativeProcess) -> Void
    private let log: @Sendable (_ name: String, _ line: String) -> Void
    private var process: NativeProcess?
    private var closed = false
    // The id of each question main asked the process -> its channel.
    private var asked: [Int: String] = [:]

    // MARK: - Initializer
    // `spawned` is handed each process the page starts.
    init(
        executable: Result<String, CallError>,
        name: String,
        grace: Duration,
        layered: Bool,
        sync: @escaping (String) -> Bool,
        spawned: @escaping (NativeProcess) -> Void,
        log: @escaping @Sendable (_ name: String, _ line: String) -> Void
    ) {
        self.executable = executable
        self.name = name
        self.grace = grace
        self.layered = layered
        self.sync = sync
        self.spawned = spawned
        self.log = log
    }

    // MARK: - Lifecycle
    func load() {
        guard !closed else { return }
        if let process {
            end(process)
            listener?.page(self, ended: .replaced)
        }
        isGone = false
        frames = Frames(name: "deckit.frames.\(getpid()).\(UUID().uuidString)")
        if frames == nil { log(name, "its frames port did not check in") }
        layers = layered && Layers.isFound ? frames.map(Layers.init) : nil
        do {
            let process = try spawn(try executable.get())
            self.process = process
            frames?.child = process.id
            spawned(process)
            Task { [weak self] in
                let status = await process.exited()
                self?.lost(process, "its process ended with status \(status)")
            }
        } catch {
            frames?.end()
            isGone = true
            let why = CallError(error).message
            Task { [weak self] in
                guard let self else { return }
                listener?.page(self, ended: .failed(why))
            }
        }
    }

    func tell(_ message: JSONValue) {
        guard let process, case let .object(members) = message, case let .string(channel)? = members["channel"] else {
            return
        }
        let body = members["payload"] ?? .null
        let envelope: Envelope
        if case let .number(id)? = members["id"] {
            let id = Int(id)
            asked[id] = channel
            envelope = .ask(id: id, channel: channel, body: body)
        } else {
            envelope = .tell(channel: channel, body: body)
        }
        do {
            try process.send(envelope)
        } catch {
            log(name, "not sent on \(channel): \(error)")
        }
    }

    func close() {
        guard !closed else { return }
        closed = true
        if let process { end(process) }
        isGone = true
        listener?.page(self, ended: .destroyed)
    }

    // MARK: - Private
    private func spawn(_ executable: String) throws -> NativeProcess {
        let relay = ProcessRelay()
        let process = try NativeProcess(
            executable: executable,
            environment: ProcessInfo.processInfo.environment,
            name: name,
            limit: 16 << 20,
            log: log,
            heard: { envelope in DispatchQueue.main.async { MainActor.assumeIsolated { relay.heard?(envelope) } } },
            ended: { DispatchQueue.main.async { MainActor.assumeIsolated { relay.ended?() } } }
        )
        relay.heard = { [weak self, weak process] envelope in
            guard let self, let process, self.process === process else { return }
            heard(envelope, from: process)
        }
        relay.ended = { [weak self, weak process] in
            guard let process else { return }
            self?.lost(process, "its stream ended")
        }
        return process
    }

    private func heard(_ envelope: Envelope, from process: NativeProcess) {
        switch envelope {
        case let .tell(channel, body):
            listener?.page(self, told: .object(["channel": .string(channel), "payload": body]))

        case let .ask(id, channel, body):
            Task { [weak self] in
                guard let self, let listener else { return }
                let message: JSONValue = .object(["channel": .string(channel), "payload": body])
                let reply = await listener.page(self, asked: message, sync: sync(channel))
                let replied: [JSONName: JSONValue] = if case let .object(members) = reply { members } else { [:] }
                let answer: Envelope = if let error = replied["error"] {
                    .failure(id: id, error: error)
                } else {
                    .answer(id: id, value: replied["value"] ?? .null)
                }
                try? process.send(answer)
            }

        case let .answer(id, value):
            guard let channel = asked.removeValue(forKey: id) else { return }
            let told: [JSONName: JSONValue] = ["channel": .string(channel), "id": .number(Double(id)), "value": value]
            listener?.page(self, told: .object(told))

        case let .failure(id, error):
            guard let channel = asked.removeValue(forKey: id) else { return }
            let told: [JSONName: JSONValue] = ["channel": .string(channel), "id": .number(Double(id)), "error": error]
            listener?.page(self, told: .object(told))
        }
    }

    // The process ended, or its stream did, unasked: what is left of its group ends, and the page is gone.
    private func lost(_ process: NativeProcess, _ why: String) {
        guard self.process === process else { return }
        end(process)
        isGone = true
        listener?.page(self, ended: .gone(why))
    }

    private func end(_ process: NativeProcess) {
        if self.process === process {
            self.process = nil
            frames?.end()
        }
        asked = [:]
        process.close()
        process.end(grace: grace)
    }
}
