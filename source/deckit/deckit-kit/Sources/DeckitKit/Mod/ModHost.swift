//
//  ModHost.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// A native mod's run in its process, as a page's runner runs a mod: it asks `load`, checks the contract's major, asks
// the layers the app stacks over deckit, tells what it read with the lifecycles it stacks (`start`, and `attach` where
// the shell is one of the layers), begins its connections, makes the instance once and starts it, `web` handed where
// the web engine is one of the layers, attaches it where the shell is, gives the exports it registered, and tells the
// run started with them; a problem is told against the run, and a start that fails tells it did not start. Asked to
// stop, it ends its windows and detaches the instance where it attached, stops it once, without waiting on a start
// still going, cuts its handles and leaves its connections.
// The app opened with no window of the mod's open calls the attached instance's open(). What the app tells or asks
// the run of its connections goes to them, and any other tell to its handles.
@MainActor
final class ModHost {
    // MARK: - Property
    // The major of the mod contract this kit speaks.
    static let major = 1

    private let type: NativeMod.Type
    private let connection: Connection
    private var run: JSONValue?
    private var instance: NativeMod?
    private var handle: DeckitHandle?
    private var web: WebHandle?
    private var shell: ShellHandle?
    private var ends: Ends?
    private var stopping: Task<Void, Never>?
    private var failures: [String] = []

    // MARK: - Initializer
    init(_ type: NativeMod.Type, connection: Connection) {
        self.type = type
        self.connection = connection
    }

    // MARK: - Public
    func begin() {
        Task { await self.load() }
    }

    func heard(_ envelope: Envelope) {
        if case let .tell(channel, body) = envelope {
            if channel == Channels.ShellWindow.appOpen.name {
                if shell != nil { instance?.open() }
                return
            }
            if ends?.heard(channel, body) != true {
                handle?.heard(channel, body)
                web?.heard(channel, body)
                shell?.heard(channel, body)
            }
            return
        }
        guard case let .ask(id, channel, body) = envelope else { return }
        switch channel {
        case Channels.DeckitRunner.stop.name:
            Task {
                await self.stop()
                self.connection.send(.answer(id: id, value: .null))
            }

        default:
            Task {
                do {
                    var answer = try await self.ends?.asked(channel, body)
                    if answer == nil { answer = self.shell?.asked(channel, body) }
                    guard let answer else {
                        throw DeckitError("no channel \(channel)")
                    }
                    self.connection.send(.answer(id: id, value: answer))
                } catch {
                    let error = error as? DeckitError ?? DeckitError(String(describing: error))
                    self.connection.send(.failure(id: id, error: .object([
                        "message": .string(error.message),
                        "kind": error.kind.map(JSONValue.string) ?? .null,
                        "stage": error.stage.map(JSONValue.string) ?? .null
                    ])))
                }
            }
        }
    }

    // MARK: - Private
    private func load() async {
        let loaded: JSONValue
        do {
            loaded = try await connection.ask(Channels.DeckitRunner.load.name, .object([:]))
        } catch {
            return log("its load was refused: \(error)")
        }
        guard case let .object(members) = loaded, let run = members["run"],
            case let .object(manifest)? = members["manifest"], case let .string(id)? = manifest["id"]
        else { return log("its load answered no run") }
        self.run = run
        let api: String = if case let .string(api)? = manifest["api"] { api } else { "" }
        guard Int(api.prefix { $0 != "." }) == Self.major else {
            return notStarted("it needs api \(api), this kit speaks \(Self.major)")
        }
        let layers = await layers()
        guard stopping == nil else { return }
        let lifecycles: JSONValue = .number(layers.contains("shell") ? 2 : 1)
        tell(Channels.DeckitRunner.described, ["run": run, "summary": .object([:]), "lifecycles": lifecycles])
        let name: String = if case let .string(name)? = manifest["name"] { name } else { id }
        let provides: Set<String> = if case let .object(provides)? = manifest["provides"] {
            Set(provides.keys.map(\.text))
        } else {
            []
        }
        let ends = Ends(connection: connection, run: run)
        let exports = Exports(id: id, provides: provides) { [weak self] problem in self?.fail(problem) }
        let granted: Set<String> = if case let .array(granted)? = members["granted"] {
            Set(granted.compactMap { if case let .string(each) = $0 { each } else { nil } })
        } else {
            []
        }
        let handle = DeckitHandle(
            id: id,
            name: name,
            connection: connection,
            run: run,
            granted: granted,
            exports: exports,
            ends: ends
        )
        let instance = type.init()
        let web = layers.contains("web") ? WebHandle(handle) : nil
        self.ends = ends
        self.handle = handle
        self.web = web
        self.instance = instance
        do {
            try await ends.begin()
        } catch {
            return notStarted("its connections did not begin: \(error)")
        }
        do {
            try await instance.start(handle, Frameworks(web: web))
        } catch {
            exports.close()
            return notStarted("its start threw: \(error)")
        }
        guard stopping == nil else { return }
        if layers.contains("shell") {
            let shell = ShellHandle(handle, carrier: carrier(members["carrier"]))
            self.shell = shell
            await shell.theme.setup()
            do {
                try await instance.attach(shell, handle, Frameworks(web: web))
            } catch {
                exports.close()
                return notStarted("its attach threw: \(error)")
            }
            guard stopping == nil else { return }
        }
        let exported = exports.close()
        for (named, export) in exported { ends.give(named, export) }
        let exportedIn = Dictionary(uniqueKeysWithValues: exported.keys.map { (JSONName($0), JSONValue.number(0)) })
        let contributions: JSONValue = .object(["exportedIn": .object(exportedIn), "awaits": ends.awaited()])
        let summary: JSONValue = .object(["exports": .bool(!exported.isEmpty)])
        tell(Channels.DeckitRunner.started, ["run": run, "contributions": contributions, "summary": summary])
    }

    private func stop() async {
        let stopping = stopping ?? Task {
            if let shell = self.shell {
                shell.end()
                await self.instance?.detach()
            }
            await self.instance?.stop()
            self.handle?.cut()
            self.web?.cut()
            self.ends?.leave()
        }
        self.stopping = stopping
        await stopping.value
    }

    // The carrier the answer to `load` named: `layer` where its classes are found, else `frames` where its port is.
    private func carrier(_ carrier: JSONValue?) -> (any SurfaceCarrier)? {
        guard let carrier else { return nil }
        if case let .object(members) = carrier, members["name"] == .string(SurfaceLayers.carrier) {
            if let layers = SurfaceLayers() { return layers }
            log("its layer carrier's classes are not found: frames are sent")
        }
        let frames = SurfaceFrames(carrier)
        if frames == nil { log("its carrier is not taken: \(carrier)") }
        return frames
    }

    // The names of the layers the app stacks over deckit on the mod's page; none where it answers none.
    private func layers() async -> Set<String> {
        let setup = try? await connection.ask(Channels.DeckitSetup.setup.name, .object([:]))
        guard case let .object(members)? = setup, case let .array(layers)? = members["layers"] else { return [] }
        return Set(layers.compactMap { layer in
            guard case let .object(fields) = layer, case let .string(name)? = fields["name"] else { return nil }
            return name
        })
    }

    private func notStarted(_ problem: String) {
        fail(problem)
        guard let run else { return }
        let last = failures.last ?? "it did not start"
        tell(Channels.DeckitRunner.notStarted, ["run": run, "problem": .string(last)])
    }

    private func fail(_ problem: String) {
        log(problem)
        failures.append(problem)
        guard let run else { return }
        tell(Channels.DeckitRunner.problem, ["run": run, "problem": .string(problem)])
    }

    private func tell(_ channel: Channel, _ body: [JSONName: JSONValue]) {
        connection.send(.tell(channel: channel.name, body: .object(body)))
    }
}
