//
//  Levels.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The levels of the desktop's stage, bottom to top. What is laid there is each level's layers in this order, a level's
// own in the order they are given: `pages`, the mods' pages with a window here; `backdrop`; `windows`, each window's
// frame, content, children and buttons, in a seat's order; `glass`, the materials under what the desktop's page draws
// as glass; `desktop`, the desktop's page; `panels`, the panel windows at an edge with their children; `views`, the
// panel windows under an anchor or at a place with theirs; `overlays`, what each page laid under them presents over
// itself, which is made from those layers and given as no part; `cursors`, the seats' cursors, over everything.
public enum Level: String, CaseIterable, Sendable {
    case pages
    case backdrop
    case windows
    case glass
    case desktop
    case panels
    case views
    case overlays
    case cursors
}

// A layer laid at a level, with where it takes the pointer, or nil where it says nothing of it.
public protocol LevelLayer {
    var input: [Rect]? { get set }
}

public enum Levels {
    // A part given for a level that is not given: the overlays.
    public struct Refusal: Error, Equatable {
        public let level: Level
    }

    // MARK: - Public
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

    // MARK: - Private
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
