//
//  Supervisor.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import Deck
import DeckitKit

// The forge daemons for one place: `command` runs forge, and `configuration` is the config.toml the main instance is
// served with, forge's own in the instance's folder when nil. Forge runs with the instance it is for given as
// `--instance`, never taken from this process. Once `live` is false it starts no daemon. A dispatch is told `by` whom:
// the mod that asked, which forge records as who dispatched the run.
@MainActor
final class Supervisor {
    // MARK: - Property
    var live = true

    private let command: String
    private let configuration: String?
    private let shell: LoginShell
    private let commands: Commands
    private let runs: Runs
    private let instances: Instances
    private let turns = Turns()
    private let stopWithin: TimeInterval = 15

    // MARK: - Initializer
    init(
        command: String,
        configuration: String?,
        shell: LoginShell,
        commands: Commands,
        runs: Runs,
        instances: Instances
    ) {
        self.command = command
        self.configuration = configuration
        self.shell = shell
        self.commands = commands
        self.runs = runs
        self.instances = instances
    }

    // MARK: - Public
    func call(_ instance: Value?, _ operation: Value?, _ args: Value?, _ by: Value?) async throws -> Value {
        let name = try Instances.name(instance)
        let given = operation?.string ?? ""
        guard let found = ForgeOperation.named(given) else { throw ModuleError("unknown forge op: \(given)") }
        if found.token, instances.token(name) == nil {
            throw ModuleError("no token: this daemon was not started from here")
        }
        let arguments = try found.arguments(Self.object(args), by ?? .null)
        if found.follows { return try await dispatch(name, arguments) }
        let out = try await forge(name, arguments, token: found.token)
        guard let json = try? JSONValue(data: Data(out.utf8)) else { return .object(["raw": .string(out)]) }
        return Value(json)
    }

    func runSchedule(_ instance: Value?, _ schedule: Value?, _ by: Value?) async throws -> Value {
        let name = try Instances.name(instance)
        let id = try ForgeOperation.word(.object(["id": schedule ?? .null]), "id")
        let listed = try await call(.string(name), .string("schedule.list"), nil, nil)
        guard case let .array(schedules) = listed.member("schedules") ?? .null,
              let found = schedules.first(where: { $0.member("id")?.string == id })
        else { throw ModuleError("schedule no longer exists: \(id)") }
        let workflow = found.member("workflow")?.string ?? ""
        guard !workflow.isEmpty, workflow != "<inline>" else {
            throw ModuleError("run now requires a registered workflow")
        }
        let arguments = try ForgeOperation.dispatch(
            path: workflow,
            inputs: Self.object(found.member("inputs")),
            parameters: .object(["source": by ?? .null, "schedule_id": .string(id)]),
            origin: .object(["kind": .string("schedule"), "id": .string(id)])
        )
        return try await dispatch(name, arguments)
    }

    func all() async throws -> Value {
        var described: [Value] = []
        for name in instances.names() {
            described.append(try await describe(name))
        }
        return .object(["main": .string(Instances.main), "instances": .array(described)])
    }

    func instance(_ instance: Value?) async throws -> Value {
        try await describe(Instances.name(instance))
    }

    func start(_ instance: Value?) async throws -> Value {
        let name = try Instances.name(instance)
        return try await turns.take(name, "start") { [unowned self] in try await launch(name) }
    }

    func stop(_ instance: Value?) async throws -> Value {
        let name = try Instances.name(instance)
        return try await turns.take(name, "stop") { [unowned self] in
            guard Self.up(try await describe(name)) else { throw ModuleError("forge is not running") }
            return try await end(name)
        }
    }

    func restart(_ instance: Value?) async throws -> Value {
        let name = try Instances.name(instance)
        return try await turns.take(name, "restart") { [unowned self] in
            _ = try await end(name)
            return try await launch(name)
        }
    }

    // The last `lines` lines of the daemon's log, 20 when none is given, read from its last 64 KiB.
    func log(_ instance: Value?, _ lines: Value?) throws -> Value {
        let file = instances.log(try Instances.name(instance))
        guard let handle = try? FileHandle(forReadingFrom: file) else { return .array([]) }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let read = min(size, 64 * 1024)
        try? handle.seek(toOffset: size - read)
        var text = String(decoding: (try? handle.readToEnd()) ?? Data(), as: UTF8.self)
        if size > read, let newline = text.firstIndex(of: "\n") { text = String(text[text.index(after: newline)...]) }
        let count = Int(lines?.number ?? 0)
        let kept = text.split(separator: "\n").map { Value.string(String($0)) }
        return .array(Array(kept.suffix(count > 0 ? count : 20)))
    }

    // MARK: - Private
    private func environment(_ token: String?) async -> [String: String] {
        var environment = await shell.environment()
        environment["FORGE_INSTANCE"] = nil
        environment["FORGE_SOCKET"] = nil
        environment["FORGE_ACCESS_TOKEN"] = token
        return environment
    }

    // A token the daemon refused (forge's exit status 6) is not sent again.
    private func refused(_ failure: CommandFailure, _ instance: String, _ sent: String?) -> ModuleError {
        if case let .failed(_, status) = failure, status == 6, let sent { instances.refuse(sent, for: instance) }
        return ModuleError(failure.description)
    }

    private func forge(_ instance: String, _ arguments: [String], token: Bool) async throws -> String {
        let sent = token ? instances.token(instance) : nil
        do {
            return try await commands.run(
                program: "forge",
                command: command,
                arguments: arguments + ["--instance", instance],
                changes: ["FORGE_INSTANCE": nil, "FORGE_SOCKET": nil, "FORGE_ACCESS_TOKEN": sent]
            )
        } catch let failure as CommandFailure {
            throw refused(failure, instance, sent)
        }
    }

    // A dispatch with `--stream`: answers once forge has taken the run, which `runs` follows from there.
    private func dispatch(_ instance: String, _ arguments: [String]) async throws -> Value {
        let sent = instances.token(instance)
        let environment = await environment(sent)
        do {
            guard let executable = Commands.executable(command, environment["PATH"] ?? "") else {
                throw CommandFailure.notStarted(program: "forge", reason: "\(command) is not found on the PATH")
            }
            let stream = RunStream(
                executable: executable,
                arguments: arguments + ["--instance", instance],
                environment: environment
            )
            return try await runs.follow(instance, stream)
        } catch let failure as CommandFailure {
            throw refused(failure, instance, sent)
        }
    }

    // A forge that answers nothing has no daemon up; one that could not be run says nothing about it.
    private func describe(_ name: String) async throws -> Value {
        var status: Value = .null
        do {
            let out = try await forge(name, ["status", "--json"], token: false)
            status = (try? JSONValue(data: Data(out.utf8))).map(Value.init) ?? .null
        } catch let error as ModuleError where error.message.hasPrefix("forge could not be run:") {
            throw error
        } catch {}
        let daemon = status.member("daemon") ?? .null
        let pid = daemon.member("pid")
        let up = pid != nil && pid != .null && pid != .number(0) && pid != .string("") && pid != .bool(false)
        return .object([
            "name": .string(name),
            "up": .bool(up),
            "daemon": up ? daemon : .null,
            "authority": .bool(instances.token(name) != nil),
            "controls": .object(["start": .bool(!up), "restart": .bool(up), "stop": .bool(up)])
        ])
    }

    // Served from the folder of its configuration: the one set for the main instance, forge's own for the others.
    private func launch(_ name: String) async throws -> Value {
        if Self.up(try await describe(name)) { throw ModuleError("forge is already running") }
        let given = name == Instances.main ? configuration : nil
        var folder: ObjCBool = false
        if let given {
            guard FileManager.default.fileExists(atPath: given, isDirectory: &folder) else {
                throw ModuleError("forge's configuration is not there: \(given)")
            }
            if folder.boolValue {
                throw ModuleError("forge's configuration is a folder; give its config.toml: \(given)")
            }
        }
        let log = instances.log(name)
        try FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        var environment = await environment(nil)
        environment["FORGE_BOOTSTRAP_FD"] = "3"
        guard live else { throw ModuleError("Forge's settings changed before the daemon started") }
        guard let executable = Commands.executable(command, environment["PATH"] ?? "") else {
            throw ModuleError(CommandFailure.notStarted(program: "forge", reason: "\(command) is not found on the PATH")
                .description)
        }
        let daemon = Daemon(
            executable: executable,
            arguments: ["serve", "--instance", name] + (given.map { ["--config", $0] } ?? []),
            environment: environment,
            folder: given.map { URL(fileURLWithPath: $0).deletingLastPathComponent() } ?? instances.home(name),
            log: log
        )
        let token: String?
        do {
            token = try await daemon.start()
        } catch let failure as CommandFailure {
            throw ModuleError(failure.description)
        }
        guard let token else {
            throw ModuleError("forge did not come up (no bootstrap token): the daemon log says why")
        }
        try instances.keep(token, for: name)
        return .null
    }

    private func end(_ name: String) async throws -> Value {
        let described = try await describe(name)
        let pid = described.member("daemon")?.member("pid")?.number
        guard Self.up(described), let pid else { return .bool(false) }
        kill(pid_t(pid), SIGTERM)
        instances.drop(name)
        let until = Date().addingTimeInterval(stopWithin)
        while Date() < until {
            if kill(pid_t(pid), 0) != 0 { return .bool(true) }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw ModuleError("forge did not stop within \(Int(stopWithin))s")
    }

    private static func up(_ described: Value) -> Bool {
        described.member("up") == .bool(true)
    }

    private static func object(_ value: Value?) -> Value {
        guard let value, value != .null, value != .bool(false), value != .string(""), value != .number(0) else {
            return .object([:])
        }
        return value
    }
}
