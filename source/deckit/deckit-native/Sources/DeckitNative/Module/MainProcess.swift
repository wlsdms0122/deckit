//
//  MainProcess.swift
//  DeckitNative
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import Deckit
import DeckitWire
import DeckitSystem

// A mod's modules on deckit, on the channels deckit-electron/main-process/main.js answers: a mod with
// system.main-process starts and calls its own, each an executable in its folder, started anew with each run and
// ended with it, and what they emit goes to the mod's page. A mod with deckit.mods reads how each mod's modules are,
// and is told when that may have changed; a restart of the app finishes nothing, so none is pending. Of what a
// module asks of the window its mod's page is in, only `isClosed` is answered: closed unless `shown` finds the page
// shown in a window. Its layer is stacked on each mod's page.
@MainActor
public final class MainProcess {
    // MARK: - Property
    // What a mod holds to run its own code outside its pages.
    public static let permission = Permission(
        id: "system.main-process",
        name: "Main Process",
        description: "It starts code in the app's main process, outside its own pages, where code can read and write "
            + "your files, reach the network and start programs."
    )
    public static let layer = Layer(name: "mainProcess")

    private let modules: Modules
    private var watching: [ObjectIdentifier: any Page] = [:] // the pages told when what `statusOf` answers changed

    // MARK: - Initializer
    // `timeout.end` is the time a module has to finish starting, and to dispose, once its run ended.
    public init(
        core: Core,
        passage: Passage,
        identity: Identity,
        runner: Runner,
        timeout: RunTimeout,
        log: Log,
        shown: @escaping @MainActor (any Page) -> Bool
    ) {
        modules = Modules(
            log: { name, line in log.info(line, from: name) },
            emit: { mod, path, name, args in
                guard let page = identity.page(of: mod) else { return }
                passage.tell(page, on: Channels.MainProcess.event, .object([
                    "path": .string(path),
                    "name": .string(name),
                    "args": .array(args)
                ]))
            },
            page: { mod, member, _ in
                guard member == "isClosed" else { throw CallError("this host shows no \(member) for a module") }
                return .bool(!(identity.page(of: mod).map(shown) ?? false))
            }
        )
        let modules = modules
        passage.declare([
            Channels.MainProcess.start,
            Channels.MainProcess.call,
            Channels.MainProcess.event,
            Channels.MainProcess.restartPending,
            Channels.MainProcess.statusOf,
            Channels.MainProcess.watch,
            Channels.MainProcess.changed
        ])
        runner.observe { notification, run in
            switch notification {
            case .willLaunch:
                modules.launching(run.mod)

            case .didFailToLaunch, .didTerminate:
                modules.ended(run.mod, within: .seconds(timeout.end))

            case .didLaunch, .willTerminate:
                break
            }
        }
        passage.answer(Channels.MainProcess.start) { payload, page in
            let mod = try identity.mod(from: page)
            guard let read = try await core.lastRead().first(where: { $0.manifest.id == mod.id }) else {
                throw CallError("\(mod.id) is not read", stage: "call")
            }
            return try await modules.start(
                Modules.Owner(id: mod.id, folder: read.folder, data: read.data),
                path: Self.text(payload["path"])
            )
        }
        passage.answer(Channels.MainProcess.call) { payload, page in
            try await modules.call(
                try identity.mod(from: page).id,
                path: Self.text(payload["path"]),
                method: Self.items(payload["method"]).map(Self.text),
                args: Self.items(payload["args"])
            )
        }
        passage.answer(Channels.MainProcess.restartPending) { _, _ in .array([]) }
        passage.answer(Channels.MainProcess.statusOf) { payload, _ in modules.statusOf(Self.text(payload["id"])) }
        passage.hear(Channels.MainProcess.watch) { [weak self] _, page in
            let identifier = ObjectIdentifier(page)
            guard let self, watching[identifier] == nil else { return }
            watching[identifier] = page
            _ = identity.whenEnds(page) { [weak self] _ in self?.watching[identifier] = nil }
        }
        _ = modules.onChange { [weak self] in
            for page in self?.watching.values.map({ $0 }) ?? [] { passage.tell(page, on: Channels.MainProcess.changed) }
        }
    }

    // MARK: - Public
    // Once the modules of every run that ended have ended.
    public func whenEnded() async {
        await modules.whenEnded()
    }

    // MARK: - Private
    private static func text(_ value: JSONValue?) -> String {
        guard case let .string(text) = value else { return "" }
        return text
    }

    private static func items(_ value: JSONValue?) -> [JSONValue] {
        guard case let .array(items) = value else { return [] }
        return items
    }
}
