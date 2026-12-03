//
//  Modules.swift
//  DeckitNative
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire
import DeckitSystem

// The modules of the mods' runs: each an executable in its mod's folder, started once in a run by the first who asks,
// its process ending with the run. A module whose process ends unasked refuses its calls ENDED, and the next start of
// its path launches it again. What a module emits goes to `emit`, and what it asks of its mod's page to `page`.
@MainActor
public final class Modules {
    // MARK: - Property
    // The mod a module starts for: its id, its folder, and the folder it keeps its data in.
    public struct Owner: Sendable {
        let id: String
        let folder: URL
        let data: URL

        public init(id: String, folder: URL, data: URL) {
            self.id = id
            self.folder = folder
            self.data = data
        }
    }

    private struct Key: Hashable {
        let mod: String
        let path: String
    }

    // A module of a run, from the first ask to start it: its process once launched, its methods once it started.
    @MainActor
    private final class Entry {
        let path: String
        var module: Module?
        var started: Task<[JSONValue], any Error>?

        init(path: String) {
            self.path = path
        }
    }

    private let log: @Sendable (_ name: String, _ line: String) -> Void
    private let emit: @MainActor (_ mod: String, _ path: String, _ name: String, _ args: [JSONValue]) -> Void
    private let page: @MainActor (_ mod: String, _ member: String, _ args: [JSONValue]) async throws -> JSONValue
    private var entries: [Key: Entry] = [:]
    private var order: [String: [String]] = [:] // mod id -> the paths of its modules, in the order they started
    private var running: Set<Key> = []
    private var failures: [String: [String: String]] = [:] // mod id -> module path -> why it did not start
    private var endings: [String: Task<Void, Never>] = [:] // mod id -> its modules' end, after its run ended
    private var listeners: [Int: () -> Void] = [:]
    private var listened = 0

    // MARK: - Initializer
    public init(
        log: @escaping @Sendable (_ name: String, _ line: String) -> Void,
        emit: @escaping @MainActor (_ mod: String, _ path: String, _ name: String, _ args: [JSONValue]) -> Void,
        page: @escaping @MainActor (_ mod: String, _ member: String, _ args: [JSONValue]) async throws -> JSONValue
    ) {
        self.log = log
        self.emit = emit
        self.page = page
    }

    // MARK: - Public
    // The module at `path` in the owner's folder, launched once in its run: answers `{ path, methods }`, its path in
    // the folder and the path of each of its methods. What is no executable in the folder does not start.
    public func start(_ owner: Owner, path given: String) async throws -> JSONValue {
        await endings[owner.id]?.value
        let key: Key
        let executable: String
        do {
            (executable, key) = try located(given, of: owner)
        } catch {
            failed(owner.id, given, error)
            throw error
        }
        let entry = entries[key] ?? begin(owner, key, executable)
        let started = try await entry.started!.value

        return .object(["path": .string(key.path), "methods": .array(started)])
    }

    // What the method at `method` of the mod's module at `path` answers. A module not started in this run is refused
    // NOT_STARTED.
    public func call(_ mod: String, path: String, method: [String], args: [JSONValue]) async throws -> JSONValue {
        let key = Key(mod: mod, path: Self.normalized(path))
        guard let entry = entries[key], let started = entry.started else {
            throw CallError("\(path) is not started; mainProcess.start() starts it", kind: "NOT_STARTED", stage: "call")
        }
        let methods = try await started.value
        guard methods.contains(.array(method.map(JSONValue.string))), let module = entry.module else {
            throw CallError("\(path) has no method \(method.joined(separator: "."))")
        }

        return try await module.ask(ModuleChannel.call, .object([
            "method": .array(method.map(JSONValue.string)),
            "args": .array(args)
        ]))
    }

    // Whether a module of the mod's runs, and why those that did not start did not, `{ running, failure }`.
    public func statusOf(_ mod: String) -> JSONValue {
        let failed = (failures[mod] ?? [:]).sorted { $0.key < $1.key }.map(\.value)
        return .object([
            "running": .bool(running.contains { $0.mod == mod }),
            "failure": failed.isEmpty ? .null : .string(failed.joined(separator: "; "))
        ])
    }

    // `listener()` is told when what `statusOf` answers may have changed. Answers its off.
    public func onChange(_ listener: @escaping () -> Void) -> () -> Void {
        listened += 1
        let id = listened
        listeners[id] = listener

        return { [weak self] in self?.listeners[id] = nil }
    }

    // The mod's run launches: what did not start before is asked again.
    public func launching(_ mod: String) {
        guard failures.removeValue(forKey: mod) != nil else { return }
        tell()
    }

    // The mod's run ended: each of its modules is asked to dispose, the last started first, each within `within`,
    // then its process ends with its group. One still starting is waited for within `within` first.
    public func ended(_ mod: String, within: Duration) {
        let entries = (order.removeValue(forKey: mod) ?? []).compactMap { path in
            self.entries.removeValue(forKey: Key(mod: mod, path: path))
        }
        guard !entries.isEmpty else { return }
        running = running.filter { $0.mod != mod }
        let before = endings[mod]
        endings[mod] = Task {
            await before?.value
            for entry in entries {
                guard let started = entry.started else { continue }
                await Self.within(within) { _ = try? await started.value }
            }
            for module in entries.reversed().compactMap(\.module) {
                await Self.within(within) { _ = try? await module.ask(ModuleChannel.dispose, .null) }
                await module.end(grace: within)
            }
            tell()
        }
    }

    // Once every module of the runs that ended has ended.
    public func whenEnded() async {
        for ending in endings.values { await ending.value }
    }

    // MARK: - Internal
    // The process of each module of the mod's that launched.
    func processes(_ mod: String) -> [pid_t] {
        (order[mod] ?? []).compactMap { path in entries[Key(mod: mod, path: path)]?.module?.id }
    }

    // MARK: - Private
    private func begin(_ owner: Owner, _ key: Key, _ executable: String) -> Entry {
        let entry = Entry(path: key.path)
        entries[key] = entry
        order[owner.id, default: []].append(key.path)
        entry.started = Task {
            do {
                let module = try Module(
                    executable: executable,
                    name: "\(owner.id) \(key.path)",
                    log: log,
                    emit: { [weak self] name, args in self?.emit(owner.id, key.path, name, args) },
                    page: { [weak self] member, args in
                        guard let self else { throw CallError("the app has ended") }
                        return try await page(owner.id, member, args)
                    },
                    ended: { [weak self] in self?.endedUnasked(key, entry) }
                )
                entry.module = module
                let answer = try await module.ask(ModuleChannel.start, .object([
                    "id": .string(owner.id),
                    "data": .string(owner.data.path(percentEncoded: false))
                ]))
                guard case let .object(members) = answer, case let .array(methods) = members["methods"] else {
                    throw CallError("\(key.path) answered no methods")
                }
                if entries[key] === entry {
                    running.insert(key)
                    tell()
                }

                return methods
            } catch {
                if entries[key] === entry {
                    forget(key)
                    failed(owner.id, key.path, error)
                    if let module = entry.module { Task { await module.end(grace: .seconds(1)) } }
                }
                throw error
            }
        }

        return entry
    }

    // The module's process ended unasked: the next start launches it again, and what it made goes with its group.
    private func endedUnasked(_ key: Key, _ entry: Entry) {
        guard entries[key] === entry else { return }
        forget(key)
        if let module = entry.module { Task { await module.end(grace: .seconds(1)) } }
        tell()
    }

    private func forget(_ key: Key) {
        entries[key] = nil
        order[key.mod]?.removeAll { $0 == key.path }
        running.remove(key)
    }

    private func failed(_ mod: String, _ path: String, _ error: any Error) {
        failures[mod, default: [:]][path] = "\(path): \(CallError(error).message)"
        tell()
    }

    private func tell() {
        for listener in listeners.values { listener() }
    }

    // The executable at `given` in the owner's folder, links followed, and its key.
    private func located(_ given: String, of owner: Owner) throws -> (String, Key) {
        let root = owner.folder.resolvingSymlinksInPath().path(percentEncoded: false)
        let file = owner.folder.appending(path: given).resolvingSymlinksInPath().path(percentEncoded: false)
        let prefix = root.hasSuffix("/") ? root : root + "/"
        var directory: ObjCBool = false
        guard file.hasPrefix(prefix),
              FileManager.default.fileExists(atPath: file, isDirectory: &directory),
              !directory.boolValue,
              FileManager.default.isExecutableFile(atPath: file)
        else { throw CallError("\(given) is no executable in the mod's folder") }

        return (file, Key(mod: owner.id, path: String(file.dropFirst(prefix.count))))
    }

    // `path` with its `.` and `..` taken out, as a path in a folder.
    private static func normalized(_ path: String) -> String {
        var parts: [Substring] = []
        for part in path.split(separator: "/") where part != "." {
            if part == "..", !parts.isEmpty, parts.last != ".." { parts.removeLast() } else { parts.append(part) }
        }

        return parts.joined(separator: "/")
    }

    // Returns once `work` has, or once `limit` has passed.
    private static func within(_ limit: Duration, _ work: @escaping @MainActor () async -> Void) async {
        let once = Once()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            Task { @MainActor in
                await work()
                once.resume(continuation)
            }
            Task { @MainActor in
                try? await Task.sleep(for: limit)
                once.resume(continuation)
            }
        }
    }
}

// A continuation resumed once, by the first who comes.
@MainActor
private final class Once {
    private var done = false

    func resume(_ continuation: CheckedContinuation<Void, Never>) {
        guard !done else { return }
        done = true
        continuation.resume()
    }
}
