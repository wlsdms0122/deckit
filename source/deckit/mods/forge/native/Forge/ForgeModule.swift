//
//  ForgeModule.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import DeckitKit

// The forge daemons, where the mod's settings say forge is: `use(places)` gives it, as the settings are read and again
// when one changes, and until it first does every method tells it is not serving. Each change of a run dispatched from
// here is sent as `run`. A changed place ends the commands the old one runs; runs outlive the places they were
// dispatched with.
final class ForgeModule: NativeModule {
    // MARK: - Property
    private let shell = LoginShell()
    private let instances = Instances()
    private lazy var runs = Runs { [unowned self] run in context.emit("run", run) }
    private var place: ForgePlace?
    private var commands: Commands?
    private var supervisor: Supervisor?

    override var methods: [String: Method] {
        [
            "use": { [unowned self] args in use(args.first ?? .null) },
            "call": { [unowned self] args in
                try await served().call(argument(args, 0), argument(args, 1), argument(args, 2), argument(args, 3))
            },
            "runSchedule": { [unowned self] args in
                try await served().runSchedule(argument(args, 0), argument(args, 1), argument(args, 2))
            },
            "instances": { [unowned self] _ in try await served().all() },
            "instance": { [unowned self] args in try await served().instance(argument(args, 0)) },
            "start": { [unowned self] args in try await served().start(argument(args, 0)) },
            "stop": { [unowned self] args in try await served().stop(argument(args, 0)) },
            "restart": { [unowned self] args in try await served().restart(argument(args, 0)) },
            "log": { [unowned self] args in try served().log(argument(args, 0), argument(args, 1)) },
            "run": { [unowned self] args in runs.run(argument(args, 0)?.string ?? "") }
        ]
    }

    // MARK: - Public
    // The daemons it started are the person's and run on after the app; the commands it runs end with it.
    override func dispose() async {
        runs.stop()
        retire()
        shell.end()
    }

    // MARK: - Private
    private func use(_ places: Value) -> Value {
        let given = ForgePlace(places)
        guard given != place else { return .null }
        retire()
        place = given
        if case let .served(command, configuration) = given {
            let commands = Commands(shell)
            self.commands = commands
            supervisor = Supervisor(
                command: command,
                configuration: configuration,
                shell: shell,
                commands: commands,
                runs: runs,
                instances: instances
            )
        }
        return .null
    }

    private func retire() {
        supervisor?.live = false
        commands?.end()
        commands = nil
        supervisor = nil
        place = nil
    }

    private func served() throws -> Supervisor {
        switch place {
        case .none:
            throw ModuleError("Forge is not serving: its settings are not read yet, or the mod has stopped")
        case let .problem(problem):
            throw ModuleError(problem)
        case .served:
            guard let supervisor else { throw ModuleError("Forge is not serving") }
            return supervisor
        }
    }

    private func argument(_ args: [Value], _ index: Int) -> Value? {
        args.indices.contains(index) ? args[index] : nil
    }
}
