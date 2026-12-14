//
//  Brain.swift
//  Bot
//
//  Created by JSilver on 12/14/26.
//

import Foundation
import Deck
import DeckitKit

// The brain in the folder `home`, read by running llmemory, `command`, through `commands`.
@MainActor
final class Brain {
    // MARK: - Property
    private static let noteIdPattern = /^[a-z0-9][a-z0-9_.-]*$/.ignoresCase()
    private static let axisPattern = /^[a-z][a-z0-9_-]*$/.ignoresCase()

    private let command: String
    private let home: String
    private let commands: Commands

    // MARK: - Initializer
    init(command: String, home: String, commands: Commands) {
        self.command = command
        self.home = home
        self.commands = commands
    }

    // MARK: - Public
    // The notes that match `query`, at most `limit` of them (1 to 50, 30 where none is given), on `axis` alone.
    func search(_ query: Value?, _ limit: Value?, _ axis: Value?) async throws -> Value {
        let text = (query?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .array([]) }
        let count = Self.count(limit, fallback: 30, most: 50)
        let arguments = ["query", "search", "--limit", String(count)] + (try Self.axisArguments(axis))
        let found = try await run(arguments, [text])
        return found.member("rows").flatMap { Self.truthy($0) ? $0 : nil } ?? .array([])
    }

    // The notes on `axis`, the last edited first, at most `limit` of them (1 to 500, 200 where none is given).
    func list(_ axis: Value?, _ limit: Value?) async throws -> Value {
        let count = Self.count(limit, fallback: 200, most: 500)
        let found = try await run(["query", "list", "--verbose"] + (try Self.axisArguments(axis)), [])
        guard case let .array(rows) = found else { return .array([]) }
        let sorted = rows.enumerated()
            .sorted { first, second in
                let firstEdited = first.element.member("edited_at")?.number ?? 0
                let secondEdited = second.element.member("edited_at")?.number ?? 0
                return firstEdited == secondEdited ? first.offset < second.offset : firstEdited > secondEdited
            }
            .map(\.element)
        return .array(Array(sorted.prefix(count)))
    }

    // `{ total, axes: [{ name, count }] }`.
    func axes() async throws -> Value {
        let stats = try await run(["query", "stats"], [])
        let total = stats.member("total").flatMap { Self.truthy($0) ? $0 : nil } ?? .number(0)
        guard case let .array(pairs)? = stats.member("axes") else {
            return .object(["total": total, "axes": .array([])])
        }
        let axes = pairs.map { pair in
            guard case let .array(members) = pair else { return Value.object([:]) }
            var axis: [String: Value] = [:]
            axis["name"] = members.first
            axis["count"] = members.dropFirst().first
            return .object(axis)
        }
        return .object(["total": total, "axes": .array(axes)])
    }

    // The note `id`, or none.
    func get(_ id: Value?) async throws -> Value {
        let found = try await run(["query", "get", "--verbose"], [try Self.noteId(id)])
        guard case let .array(notes) = found, let note = notes.first, Self.truthy(note) else { return .null }
        return note
    }

    // The notes nearest the note `id`.
    func related(_ id: Value?) async throws -> Value {
        let found = try await run(["query", "neighbors", "--id", try Self.noteId(id), "--k", "8"], [])
        guard case .array = found else { return .array([]) }
        return found
    }

    // MARK: - Private
    private func run(_ arguments: [String], _ operands: [String]) async throws -> Value {
        let out: String
        do {
            out = try await commands.run(
                program: "llmemory",
                command: command,
                arguments: arguments + ["--json", "--home", home, "--"] + operands
            )
        } catch let failure as CommandFailure {
            throw ModuleError(failure.description)
        }
        guard let parsed = try? JSONValue(data: Data(out.utf8)) else {
            throw ModuleError("llmemory answered something that is not JSON")
        }
        return Value(parsed)
    }

    private static func count(_ limit: Value?, fallback: Int, most: Int) -> Int {
        let given = limit?.number ?? (limit?.string).flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard let given, given.isFinite, given.rounded(.down) != 0 else { return fallback }
        return Int(min(Double(most), max(1, given.rounded(.down))))
    }

    private static func axisArguments(_ axis: Value?) throws -> [String] {
        guard let axis, truthy(axis) else { return [] }
        let checked = axis.string ?? ""
        guard checked.wholeMatch(of: Self.axisPattern) != nil else { throw ModuleError("bad axis: \(checked)") }
        return ["--axis", checked]
    }

    private static func noteId(_ id: Value?) throws -> String {
        let checked = id.flatMap { truthy($0) ? $0.string : nil } ?? ""
        guard checked.wholeMatch(of: Self.noteIdPattern) != nil else { throw ModuleError("bad note id: \(checked)") }
        return checked
    }

    private static func truthy(_ value: Value) -> Bool {
        switch value {
        case .null:
            false
        case let .bool(bool):
            bool
        case let .number(number):
            number != 0 && !number.isNaN
        case let .string(string):
            !string.isEmpty
        default:
            true
        }
    }
}
