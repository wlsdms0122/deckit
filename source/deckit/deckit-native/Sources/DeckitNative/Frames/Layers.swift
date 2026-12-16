//
//  Layers.swift
//  DeckitNative
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Deck

// The app's end of the `layer` carrier of one native process: the id of the context its process last told for each
// surface. It names the port of `frames`, which a process whose classes are missing sends over instead; a surface no
// context was told for is the frames'. `isFound` is whether the classes that show and picture a context are.
@MainActor
public final class Layers {
    // MARK: - Property
    public static let name = "layer"
    public static var isFound: Bool {
        guard let host = NSClassFromString("CALayerHost") as? NSObject.Type else { return false }
        let hosts = host.instancesRespond(to: NSSelectorFromString("setContextId:"))
        return hosts && NSClassFromString("CARenderer") != nil
    }

    public let frames: Frames
    // What the answer to `load` tells the process: the carrier and the name of the frames' port.
    public var carrier: JSONValue {
        .object(["name": .string(Self.name), "port": .string(frames.name)])
    }

    private var contexts: [Int: UInt32] = [:]
    private var watchers: [Int: () -> Void] = [:]

    // MARK: - Initializer
    public init(_ frames: Frames) {
        self.frames = frames
    }

    // MARK: - Public
    // The id of the context last told for the surface `id`; nil before one is.
    public func context(of id: Int) -> UInt32? {
        contexts[id]
    }

    // The process told the surface `id` is shown by the context `context`.
    public func shown(_ id: Int, context: UInt32) {
        contexts[id] = context
        watchers[id]?()
    }

    // `heard` hears each change of what is shown for the surface `id`, by either carrier, until it is dropped.
    public func watch(_ id: Int, _ heard: @escaping () -> Void) {
        watchers[id] = heard
        frames.watch(id, heard)
    }

    // Drops the context told and the frames held for the surface `id`, and its watcher.
    public func drop(_ id: Int) {
        contexts[id] = nil
        watchers[id] = nil
        frames.drop(id)
    }
}
