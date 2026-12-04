//
//  Levels.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

public enum Levels {
    // A part given for a level that is not given: the overlays.
    public struct Refusal: Error, Equatable {
        public let level: Level
    }

    // The layers of `parts` that lie under the pages' overlays, bottom to top. A level left out lays nothing.
    public static func under<Layer>(_ parts: [Level: [Layer]]) throws -> [Layer] {
        try stacked(parts, Level.allCases.prefix { $0 != .overlays })
    }

    // The layers of `parts` that lie over the pages' overlays, bottom to top.
    public static func over<Layer>(_ parts: [Level: [Layer]]) throws -> [Layer] {
        try stacked(parts, Level.allCases.drop { $0 != .overlays }.dropFirst())
    }

    // `parts` with the level `level` taking the pointer over all of `rect` and every level over it taking it nowhere.
    public static func heldAt<Layer: LevelLayer>(
        _ parts: [Level: [Layer]],
        level: Level,
        rect: Rect
    ) throws -> [Level: [Layer]] {
        try known(parts)
        if level == .overlays { throw Refusal(level: level) }
        let top = order(level)
        return Dictionary(
            uniqueKeysWithValues: parts.map { name, layers in
                let at = order(name)
                guard at >= top else { return (name, layers) }
                return (
                    name,
                    layers.map { layer in
                        var layer = layer
                        layer.input = at == top ? [rect] : []
                        return layer
                    }
                )
            }
        )
    }

    private static func stacked<Layer>(_ parts: [Level: [Layer]], _ levels: some Sequence<Level>) throws -> [Layer] {
        try known(parts)
        return levels.flatMap { level in parts[level] ?? [] }
    }

    // No part is the overlays', which are made from what is laid under them.
    private static func known<Layer>(_ parts: [Level: [Layer]]) throws {
        if parts[.overlays] != nil { throw Refusal(level: .overlays) }
    }

    private static func order(_ level: Level) -> Int {
        Level.allCases.firstIndex(of: level)!
    }
}
