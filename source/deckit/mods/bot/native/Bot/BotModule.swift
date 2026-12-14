//
//  BotModule.swift
//  Bot
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// The bot's brain, where its settings say it is: `use(configuration)` gives it, as the settings are read and again
// when they change, and answers whether it is served anew; until it first does, every `brain` method tells it is not
// serving. A changed configuration ends the commands the old one runs.
final class BotModule: NativeModule {
    // MARK: - Property
    private let shell = LoginShell()
    private var place: BrainPlace?
    private var commands: Commands?
    private var brain: Brain?

    override var methods: [String: Method] {
        [
            "use": { [unowned self] args in .bool(use(args.first ?? .null)) },
            "brain.search": { [unowned self] args in
                try await served().search(argument(args, 0), argument(args, 1), argument(args, 2))
            },
            "brain.list": { [unowned self] args in try await served().list(argument(args, 0), argument(args, 1)) },
            "brain.axes": { [unowned self] _ in try await served().axes() },
            "brain.get": { [unowned self] args in try await served().get(argument(args, 0)) },
            "brain.related": { [unowned self] args in try await served().related(argument(args, 0)) }
        ]
    }

    // MARK: - Public
    // The commands it runs end with it.
    override func dispose() async {
        retire()
        shell.end()
    }

    // MARK: - Private
    private func use(_ configuration: Value) -> Bool {
        let given = BrainPlace(configuration)
        guard given != place else { return false }
        retire()
        place = given
        if case let .served(command, home) = given {
            let commands = Commands(shell)
            self.commands = commands
            brain = Brain(command: command, home: home, commands: commands)
        }
        return true
    }

    private func retire() {
        commands?.end()
        commands = nil
        brain = nil
        place = nil
    }

    private func served() throws -> Brain {
        switch place {
        case .none:
            throw ModuleError("Bot is not serving the brain: its settings are not read yet, or the mod has stopped")
        case let .problem(problem):
            throw ModuleError(problem)
        case .served:
            guard let brain else { throw ModuleError("Bot is not serving the brain") }
            return brain
        }
    }

    private func argument(_ args: [Value], _ index: Int) -> Value? {
        args.indices.contains(index) ? args[index] : nil
    }
}
