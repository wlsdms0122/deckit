//
//  Anchor.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck

// A rect a window's mod names in the window's content, for one mod to stand a view of its own under: `id` what it is
// named by among its mod's, `rect` in the window's content, and `mod` the id of the one mod that may bind to it.
public struct Anchor: Hashable, Sendable {
    // What a view binds by: the mod whose window tells the anchor, and the anchor's id.
    public struct Name: Hashable, Sendable {
        // MARK: - Property
        public var mod: String
        public var id: String

        // MARK: - Initializer
        public init(mod: String, id: String) {
            self.mod = mod
            self.id = id
        }

        // MARK: - Public
        // The name `value` is, or nil for another shape.
        public static func of(_ value: JSONValue) -> Name? {
            guard let mod = named(value["mod"]), let id = named(value["id"]) else { return nil }
            return Name(mod: mod, id: id)
        }
    }

    // MARK: - Property
    // The longest id of an anchor and of a mod.
    public static let longest = 128

    public var id: String
    public var rect: Rect
    public var mod: String

    // MARK: - Initializer
    public init(id: String, rect: Rect, mod: String) {
        self.id = id
        self.rect = rect
        self.mod = mod
    }

    // MARK: - Public
    // The anchors a window's mod tells, `anchors`, as they are kept, or nil for another shape or for an id named twice.
    public static func heldTo(_ anchors: JSONValue) -> [Anchor]? {
        guard case let .array(values) = anchors else { return nil }
        var held: [Anchor] = []
        for value in values {
            guard let rect = rectOf(value["rect"]), let id = named(value["id"]), let mod = named(value["mod"]),
                !held.contains(where: { $0.id == id })
            else { return nil }
            held.append(Anchor(id: id, rect: rect, mod: mod))
        }
        return held
    }

    // MARK: - Private
    private static func named(_ value: JSONValue?) -> String? {
        guard let text = value?.string, !text.isEmpty, text.utf16.count <= longest else { return nil }
        return text
    }

    // A rect no wider and no higher than 0 at the least, or nil.
    private static func rectOf(_ value: JSONValue?) -> Rect? {
        guard let x = value?["x"]?.finite, let y = value?["y"]?.finite, let width = value?["width"]?.finite,
            let height = value?["height"]?.finite, width >= 0, height >= 0
        else { return nil }
        return Rect(x: x, y: y, width: width, height: height)
    }
}
