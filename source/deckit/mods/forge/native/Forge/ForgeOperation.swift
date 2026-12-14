//
//  ForgeOperation.swift
//  Forge
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import Deck
import DeckitKit

// An operation of `call`: the arguments it gives forge from the call's `args` and who asked (`by`), whether it sends
// the instance's token, and whether it is a dispatch followed over forge's stream.
struct ForgeOperation {
    // MARK: - Property
    let arguments: (Value, Value) throws -> [String]
    let token: Bool
    let follows: Bool

    // MARK: - Initializer
    init(token: Bool = true, follows: Bool = false, arguments: @escaping (Value, Value) throws -> [String]) {
        self.arguments = arguments
        self.token = token
        self.follows = follows
    }

    // MARK: - Public
    static func named(_ name: String) -> ForgeOperation? {
        switch name {
        case "status":
            ForgeOperation(token: false) { _, _ in ["status", "--json"] }
        case "service.status", "service.list", "service.reload", "resource.list", "workflow.active", "schedule.list":
            ForgeOperation { _, _ in name.split(separator: ".").map(String.init) + ["--json"] }
        case "service.run", "service.shutdown", "service.restart":
            ForgeOperation { args, _ in
                ["service", String(name.dropFirst("service.".count)), try serviceName(args), "--json"]
            }
        case "service.send":
            ForgeOperation { args, _ in
                let payload = try json(args.member("payload") ?? .object([:]))
                return ["service", "send", try serviceName(args), "--payload", payload, "--json"]
            }
        case "resource.read", "workflow.describe":
            ForgeOperation { args, _ in
                name.split(separator: ".").map(String.init) + [try word(args, "path"), "--json"]
            }
        case "workflow.cancel":
            ForgeOperation { args, _ in ["workflow", "cancel", try word(args, "run_id"), "--json"] }
        case "workflow.dispatch":
            ForgeOperation(follows: true) { args, by in
                try dispatch(
                    path: word(args, "path"),
                    inputs: args.member("inputs") ?? .object([:]),
                    parameters: .object(["source": by]),
                    origin: .object(["kind": .string("manual"), "id": by])
                )
            }
        case "schedule.create":
            ForgeOperation { args, _ in try scheduleCreation(args) }
        case "schedule.enable", "schedule.disable", "schedule.delete":
            ForgeOperation { args, _ in name.split(separator: ".").map(String.init) + [try word(args, "id"), "--json"] }
        default:
            nil
        }
    }

    // `forge workflow dispatch --stream` of the workflow at `path`.
    static func dispatch(path: String, inputs: Value, parameters: Value, origin: Value) throws -> [String] {
        [
            "workflow",
            "dispatch",
            path,
            "--stream",
            "--inputs",
            try json(inputs),
            "--parameters",
            try json(parameters),
            "--origin",
            try json(origin)
        ]
    }

    // A word of `args` given to forge, which is neither empty nor read as an option.
    static func word(_ args: Value, _ key: String) throws -> String {
        let value = text(args.member(key))
        guard !value.isEmpty, !value.hasPrefix("-") else { throw ModuleError("bad workflow \(key)") }
        return value
    }

    // MARK: - Private
    private static func serviceName(_ args: Value) throws -> String {
        let name = text(args.member("name"))
        guard name.wholeMatch(of: #/[a-zA-Z][a-zA-Z0-9_-]*/#) != nil else {
            throw ModuleError("bad service name: \(name)")
        }
        return name
    }

    private static func scheduleCreation(_ args: Value) throws -> [String] {
        var arguments = [
            "schedule",
            "create",
            "--json",
            "--workflow",
            try word(args, "workflow"),
            "--inputs",
            try json(args.member("inputs") ?? .object([:]))
        ]
        let trigger = args.member("trigger")
        for key in ["every", "at", "once", "after", "timezone", "days"] {
            guard let value = trigger?.member(key), value != .null else { continue }
            arguments.append("--\(key)=\(text(value))")
        }
        let concurrency = text(args.member("concurrency"))
        if !concurrency.isEmpty, concurrency != "0", concurrency != "false" {
            arguments.append("--concurrency=\(concurrency)")
        }
        return arguments
    }

    private static func text(_ value: Value?) -> String {
        switch value {
        case let .string(string):
            string
        case let .number(number):
            number.rounded() == number && abs(number) < 1e15 ? String(Int64(number)) : String(number)
        case let .bool(bool):
            String(bool)
        default:
            ""
        }
    }

    private static func json(_ value: Value) throws -> String {
        String(decoding: try JSONWriter().write(value.json), as: UTF8.self)
    }
}
