//
//  NotificationsCenter.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The record of what mods post, newest first: it keeps each, lets a sender's through at the rate, shows them as toasts
// while a drawer is there, as many as fit with the rest queued, and as the system's while the app is not in front,
// and runs a pressed one's command on its sender through deckit/commands.
@MainActor
final class NotificationsCenter {
    // MARK: - Property
    private let deckit: DeckitHandle
    private let commands: () -> Value?
    private let now: () -> Double
    private(set) var kept: [NotificationRecord] = []
    private var sent: [String: [Double]] = [:]
    private var fresh: [NotificationRecord] = []
    private var queue: [NotificationRecord] = []
    private var toasts: Set<String> = []
    private var listeners: [Int: () -> Void] = [:]
    private var listened = 0
    private var drawer: NotificationsDrawer?
    private var drawn = 0
    private var isDraining = false

    // MARK: - Initializer
    init(
        deckit: DeckitHandle,
        commands: @escaping () -> Value?,
        now: @escaping () -> Double = { Date().timeIntervalSince1970 * 1000 }
    ) {
        self.deckit = deckit
        self.commands = commands
        self.now = now
    }

    // MARK: - Public
    // What storage kept, read once as the mod starts.
    func load() async {
        guard case let .array(all)? = try? await deckit.storage.records.get(NotificationsModel.key) else { return }
        kept = all.compactMap(NotificationRecord.init)
        changed()
    }

    // A sender's connection: it posts, removes its own and lists its own.
    func exports(for connection: Exports.Connection) -> Value {
        let sender = NotificationSender(id: connection.credential.mod, name: connection.mod.name)
        return .object([
            "post": .function(Function { [weak self] args in
                guard let self else { return .null }
                return .string(try await post(args.first, from: sender))
            }),
            "remove": .function(Function { [weak self] args in
                guard let id = args.first?.string else {
                    throw NotificationsError.invalid("remove takes (id), a string")
                }
                return .bool(await self?.remove(id, of: sender.id) ?? false)
            }),
            "list": .function(Function { [weak self] _ in
                .array(await self?.kept.filter { $0.sender.id == sender.id }.map(\.listed) ?? [])
            })
        ])
    }

    func post(_ given: Value?, from sender: NotificationSender) throws -> String {
        let record = try NotificationsModel.posted(given, sender: sender, id: Self.newId(), now: now())
        kept.insert(record, at: 0)
        kept = Array(kept.prefix(NotificationsModel.keep))
        changed()
        if allowed(sender.id) {
            fresh.append(record)
            drain()
        }
        return record.id
    }

    // A press on one, or on its action at `action`: it is taken away and what it names runs on its sender.
    func press(_ id: String, action: Int? = nil) {
        guard let record = kept.first(where: { $0.id == id }) else { return }
        let pressed: NotificationAction? = if let action {
            record.actions.indices.contains(action) ? record.actions[action] : nil
        } else {
            record.press
        }
        take(id)
        guard let pressed, let command = pressed.command else { return }
        Task {
            do {
                guard case let .function(run)? = commands()?.member("run") else {
                    throw NotificationsError(message: "no mod runs commands now")
                }
                _ = try await run.call([.string(record.sender.id), .string(command), pressed.args])
            } catch {
                Self.log("\(record.title.isEmpty ? record.body : record.title) did not run: \(error)")
            }
        }
    }

    @discardableResult
    func remove(_ id: String, of sender: String? = nil) -> Bool {
        guard kept.contains(where: { $0.id == id && (sender == nil || $0.sender.id == sender) }) else { return false }
        take(id)
        return true
    }

    func clear() {
        for record in kept {
            remove(record.id)
        }
    }

    func onChange(_ listener: @escaping () -> Void) -> () -> Void {
        listened += 1
        let key = listened
        listeners[key] = listener
        return { [weak self] in self?.listeners[key] = nil }
    }

    // The screen draws the toasts until the returned call.
    func draw(with given: NotificationsDrawer) -> () -> Void {
        drawn += 1
        let turn = drawn
        drawer = given
        return { [weak self] in
            guard let self else { return }
            if drawn == turn { drawer = nil }
            toasts.removeAll()
            queue.removeAll()
        }
    }

    func toastGone(_ id: String) {
        if toasts.remove(id) != nil { fill() }
    }

    // MARK: - Private
    private func allowed(_ sender: String) -> Bool {
        let at = now()
        let recent = NotificationsModel.recent(sent[sender] ?? [], at: at)
        let lets = recent.count < NotificationsModel.rateCount
        sent[sender] = lets ? recent + [at] : recent
        return lets
    }

    private func drain() {
        guard !isDraining else { return }
        isDraining = true
        Task {
            defer { isDraining = false }
            while !fresh.isEmpty {
                let next = fresh.removeFirst()
                let front = await drawer?.active() ?? false
                guard kept.contains(where: { $0.id == next.id }) else { continue }
                if drawer != nil {
                    queue.append(next)
                    fill()
                }
                if !front { await showOnSystem(next) }
            }
        }
    }

    private func fill() {
        while let drawer, !queue.isEmpty, toasts.count < NotificationsModel.toasts {
            let next = queue.removeFirst()
            guard kept.contains(where: { $0.id == next.id }) else { continue }
            toasts.insert(next.id)
            drawer.show(next)
        }
    }

    private func showOnSystem(_ record: NotificationRecord) async {
        do {
            let shown = try await deckit.notifications.show(
                title: record.title,
                body: record.body,
                silent: record.silent
            )
            _ = shown.onPress { [weak self] in self?.press(record.id) }
        } catch {
            Self.log("the system did not show one: \(error)")
        }
    }

    private func take(_ id: String) {
        guard let place = kept.firstIndex(where: { $0.id == id }) else { return }
        kept.remove(at: place)
        if toasts.remove(id) != nil { drawer?.hide(id) }
        changed()
        fill()
    }

    private func changed() {
        let stored = Value.array(kept.map(\.value))
        Task {
            do {
                try await deckit.storage.records.set(NotificationsModel.key, stored)
            } catch {
                Self.log("the record is not kept: \(error)")
            }
        }
        for listener in listeners.values {
            listener()
        }
    }

    private static func newId() -> String {
        (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    }

    private static func log(_ line: String) {
        FileHandle.standardError.write(Data("[notifications] \(line)\n".utf8))
    }
}
