//
//  Runtime.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// What runs the mods: which deckit, in which app, and what runs it; the folders deckit keeps the mods and their data
// in, and the file it logs to; the app's restart.
@MainActor
public final class Runtime {
    // MARK: - Property
    // MARK: - Initializer
    // `kept` is where the core keeps the mods it installed and their data, as it initialized.
    public init(passage: Passage, about: About, kept: InitializeResult, log: Log, machine: any MachineApp) {
        passage.declare([Channels.DeckitRuntime.about, Channels.DeckitRuntime.folders, Channels.DeckitRuntime.restart])
        passage.answer(Channels.DeckitRuntime.about) { _, _ in
            .object([
                "version": .string(about.version),
                "source": .string(about.source),
                "name": .string(about.name),
                "home": .string(Self.written(about.home)),
                "app": .string("\(machine.app.name) \(machine.app.version)"),
                "engines": .array(machine.engines.map { engine in
                    .object([
                        "key": .string(engine.key),
                        "name": .string(engine.name),
                        "version": .string(engine.version)
                    ])
                })
            ])
        }
        passage.answer(Channels.DeckitRuntime.folders) { _, _ in
            .object([
                "mods": .string(Self.written(kept.mods)),
                "data": .string(Self.written(kept.data)),
                "log": .string(Self.written(log.file))
            ])
        }
        passage.answer(Channels.DeckitRuntime.restart) { _, _ in
            machine.restart()
            return .bool(true)
        }
    }

    // MARK: - Public
    // MARK: - Private
    // A path as the wire writes every path, with no slash at its end.
    private static func written(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
