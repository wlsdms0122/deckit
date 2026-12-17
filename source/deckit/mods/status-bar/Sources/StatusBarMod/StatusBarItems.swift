//
//  StatusBarItems.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation
import DeckitKit

// The items of the status bar as they stand, whether a screen draws them or not: what mods declare to
// `status-bar/items`, what each running mod set, the order they came in, kept so an item that comes back takes its
// old place, and which of them are fixed, kept as the person changes it.
@MainActor
final class StatusBarItems {
    // MARK: - Property
    private static let signals = ["contributions-changed", "owner-changed"]
    private static let fixedRecord = "fixed"
    private static let orderRecord = "order"

    private let deckit: DeckitHandle
    // Mod id to what it declared, and the ids in the mods' order.
    private var declared: [String: StatusBarDeclared] = [:]
    private var declaredIds: [String] = []
    // Mod id to its item as it last set it, and the ids in the order they were first set.
    private var held: [String: StatusBarHeld] = [:]
    private var heldIds: [String] = []
    private var order: [String] = []
    private(set) var fixed = StatusBarModel.fixedAtFirst
    private var listeners: [UUID: () -> Void] = [:]
    private var offs: [Off] = []
    private var ready: Task<Void, Never>?

    // MARK: - Initializer
    init(deckit: DeckitHandle) {
        self.deckit = deckit
    }

    // MARK: - Public
    // The kept lists read, and what is declared read once and again after each signal of the interface.
    func start() async {
        let records = deckit.storage.records
        if let kept = try? await records.get(Self.fixedRecord), let ids = Self.ids(kept) { fixed = ids }
        if let kept = try? await records.get(Self.orderRecord), let ids = Self.ids(kept) { order = ids }
        for signal in Self.signals {
            let off = try? deckit.events.on("\(StatusBarModel.interface):\(signal)") { [weak self] _ in
                Task { await self?.read() }
            }
            if let off { offs.append(off) }
        }
        let first = Task { await read() }
        ready = first
        await first.value
    }

    // The exports for a connection: `set(item)` gives the mod's item, or what changes of the one it declared, and
    // `remove()` takes it back. Another shape is refused, kind INVALID_ARGUMENT, as is a glyph the kit does not draw.
    func exports(for connection: Exports.Connection) -> Value {
        let id = connection.credential.mod
        let name = connection.mod.name
        return .object([
            "set": .function(Function { [weak self] args in
                try await self?.set(args.first ?? .null, of: id, named: name)
                return .null
            }),
            "remove": .function(Function { [weak self] _ in
                await self?.leave(id)
                return .null
            })
        ])
    }

    // A mod's item goes with its connection.
    func leave(_ id: String) {
        guard held.removeValue(forKey: id) != nil else { return }
        heldIds.removeAll { $0 == id }
        changed()
    }

    // The items in the order they came, as it is kept; one whose glyph the kit does not draw is left out.
    func standing() -> [StatusBarItem] {
        let items = order.compactMap { id in
            if let item = held[id] { return StatusBarItem(id: id, held: item) }
            return declared[id].map { StatusBarItem(id: id, held: StatusBarModel.rest(of: $0)) }
        }
        return items.filter { $0.icon.map(StatusBarGlyph.draws) ?? true }
    }

    // The item `id` fixed, `on`, or fixed no more: the list is kept whole from then on.
    func fix(_ id: String, on: Bool) {
        fixed = StatusBarModel.fixed(fixed, id: id, on: on)
        let kept = Value.array(fixed.map(Value.string))
        Task { try? await deckit.storage.records.set(Self.fixedRecord, kept) }
        changed()
    }

    // `listener` is called each time what stands may have changed, until its off.
    func onChange(_ listener: @escaping () -> Void) -> () -> Void {
        let key = UUID()
        listeners[key] = listener
        return { [weak self] in self?.listeners[key] = nil }
    }

    func end() {
        offs.forEach { $0() }
        offs.removeAll()
        listeners.removeAll()
    }

    // MARK: - Private
    private func set(_ given: Value, of id: String, named name: String) async throws {
        await ready?.value
        guard let item = StatusBarModel.held(given, declared: declared[id]),
              item.declared.icon.map(StatusBarGlyph.draws) ?? true
        else {
            throw DeckitError(stage: "call", kind: "INVALID_ARGUMENT", "\(name) set an item of another shape")
        }
        if held.updateValue(item, forKey: id) == nil { heldIds.append(id) }
        arrived()
        changed()
    }

    // What mods declare, one item a mod, the first it declares; an entry of another shape is left out. What a mod set
    // stays over what it declares now; one that declares an item where it did not, or no more, sets its item anew.
    private func read() async {
        guard let contributions = try? await deckit.exports.contributions(StatusBarModel.interface) else { return }
        var next: [String: StatusBarDeclared] = [:]
        var nextIds: [String] = []
        for contribution in contributions {
            let id = contribution.credential.mod
            guard let item = StatusBarModel.declared(contribution.entry), next[id] == nil else {
                FileHandle.standardError.write(Data("[status-bar] an item \(id) declares is left out\n".utf8))
                continue
            }
            next[id] = item
            nextIds.append(id)
        }
        for id in heldIds {
            guard let item = held[id] else { continue }
            if (declared[id] == nil) != (next[id] == nil) {
                held[id] = nil
            } else if let now = next[id] {
                held[id] = StatusBarHeld(declared: now, label: item.label, count: item.count, tone: item.tone)
            }
        }
        heldIds.removeAll { held[$0] == nil }
        declared = next
        declaredIds = nextIds
        arrived()
        changed()
    }

    // The items that stand now are in the kept order from here on, one new to it at its newest end.
    private func arrived() {
        let next = StatusBarModel.order(order, with: declaredIds + heldIds)
        guard next.count != order.count else { return }
        order = next
        let kept = Value.array(next.map(Value.string))
        Task { try? await deckit.storage.records.set(Self.orderRecord, kept) }
    }

    private func changed() {
        listeners.values.forEach { $0() }
    }

    private static func ids(_ value: Value) -> [String]? {
        guard case let .array(values) = value else { return nil }
        let ids = values.compactMap(\.string)
        return ids.count == values.count ? ids : nil
    }
}
