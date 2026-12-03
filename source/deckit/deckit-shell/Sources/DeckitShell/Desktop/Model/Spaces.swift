//
//  Spaces.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The spaces of the world, each a desktop, in their order, as they are kept. A space's `id` is the count of the ids
// made as it was made, written in digits, never made twice; `name` is what a person reads it as; `background` a colour
// as CSS writes one, or nil for the shell's own. There is always one space at least. Which space a window or a seat is
// in is the window manager's.
public struct Spaces: Sendable {
    public struct Space: Hashable, Codable, Sendable {
        // MARK: - Property
        public var id: String
        public var name: String
        public var background: String?

        // MARK: - Initializer
        public init(id: String, name: String, background: String? = nil) {
            self.id = id
            self.name = name
            self.background = background
        }
    }

    // What is kept as the host app quits, for the spaces as it starts again: how many ids were made, and the spaces.
    public struct Kept: Hashable, Codable, Sendable {
        // MARK: - Property
        public var made: Int
        public var spaces: [Space]

        // MARK: - Initializer
        public init(made: Int, spaces: [Space]) {
            self.made = made
            self.spaces = spaces
        }
    }

    // MARK: - Property
    // The space there is as the host app first starts.
    public static let firstSpace = Space(id: "1", name: "Desktop")

    // How many ids were made.
    private var made: Int
    // The spaces in their order.
    public private(set) var list: [Space]

    public var first: String { list[0].id }

    // What is kept as the host app quits.
    public var kept: Kept { Kept(made: made, spaces: list) }

    // MARK: - Initializer
    // The spaces `kept` holds, or the one space there is at first where it is nil.
    public init(_ kept: Kept? = nil) {
        made = kept?.made ?? Int(Self.firstSpace.id)!
        list = kept.flatMap { $0.spaces.isEmpty ? nil : $0.spaces } ?? [Self.firstSpace]
    }

    // MARK: - Public
    public func has(_ id: String) -> Bool {
        list.contains { $0.id == id }
    }

    // The id of the space `step` after `id` in the order, before it for a step below 0, or nil past either end.
    public func beside(_ id: String, _ step: Int) -> String? {
        guard let at = list.firstIndex(where: { $0.id == id }), list.indices.contains(at + step) else { return nil }
        return list[at + step].id
    }

    // A space named `name`, its background the shell's own, last in the order: answers its id.
    @discardableResult
    public mutating func add(_ name: String) -> String {
        made += 1
        let id = String(made)
        list.append(Space(id: id, name: name))
        return id
    }

    // The space `id` is no more: answers the space its windows and seats go to, the one before it, or after it where it
    // is first. The one space there is stays.
    @discardableResult
    public mutating func remove(_ id: String) -> String? {
        let to = beside(id, -1) ?? beside(id, 1)
        if to != nil { list.removeAll { $0.id == id } }
        return to
    }

    public mutating func rename(_ id: String, _ name: String) {
        for at in list.indices where list[at].id == id { list[at].name = name }
    }

    public mutating func setBackground(_ id: String, _ background: String?) {
        for at in list.indices where list[at].id == id { list[at].background = background }
    }

    // The spaces in the order of `ids`, each space's id once.
    public mutating func reorder(_ ids: [String]) {
        list = ids.compactMap { id in list.first { $0.id == id } }
    }

    // MARK: - Private
}
