//
//  Frames.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation
import IOSurface
import Deck
import DeckitMach
import DeckitWire

// The app's end of the `frames` carrier of one native process: a port checked in under a name made for it, which
// takes notes only from the child's pid. Each buffer the process hands, an IOSurface sent once as a Mach port, is kept
// by its surface id, generation and index; a newer generation of a surface drops the buffers of the ones before it.
// Per surface id, the IOSurface of the last ready note of its latest generation is held, and kept once the carrier
// ends, until the app drops it.
@MainActor
public final class Frames {
    // MARK: - Property
    public let name: String
    // Hears the surface id whose held IOSurface changed.
    public var onFrame: ((Int) -> Void)?
    // What the answer to `load` tells the process: the carrier and the name of its port.
    public var carrier: JSONValue {
        .object(["name": .string(FrameNote.carrier), "port": .string(name)])
    }

    // The pid whose notes count; none are taken before it is known.
    public internal(set) var child: pid_t?
    private var receiver: FrameReceiver?
    private var buffers: [FrameBuffer: IOSurfaceRef] = [:]
    private var generations: [Int: UInt64] = [:]
    private var held: [Int: IOSurfaceRef] = [:]
    private var watchers: [Int: () -> Void] = [:]

    // MARK: - Initializer
    // Nil where the port does not check in.
    init?(name: String) {
        guard let receiver = FrameReceiver(name: name) else { return nil }
        self.name = name
        self.receiver = receiver
        receiver.start { [weak self] note, port, sender in
            guard let self else { return deckit_mach_release(port) }
            received(note, port: port, from: sender)
        }
    }

    // MARK: - Lifecycle
    // Its port ends; what it holds stays.
    func end() {
        receiver?.end()
        receiver = nil
        buffers = [:]
    }

    func received(_ note: FrameNote, port: mach_port_t, from sender: pid_t) {
        guard receiver != nil, let child, sender == child else { return deckit_mach_release(port) }
        let buffer = FrameBuffer(surface: note.surface, generation: note.generation, index: note.index)
        let latest = generations[note.surface] ?? 0
        switch note.kind {
        case .buffer:
            let surface = IOSurfaceLookupFromMachPort(port)
            deckit_mach_release(port)
            guard let surface, note.generation >= latest else { return }
            if note.generation > latest {
                generations[note.surface] = note.generation
                buffers = buffers.filter { $0.key.surface != note.surface }
            }
            buffers[buffer] = surface

        case .ready:
            deckit_mach_release(port)
            guard note.generation == latest, let surface = buffers[buffer] else { return }
            held[note.surface] = surface
            watchers[note.surface]?()
            onFrame?(note.surface)
        }
    }

    // MARK: - Public
    // The IOSurface held for the surface `id`.
    public func surface(of id: Int) -> IOSurfaceRef? {
        held[id]
    }

    // `heard` hears each change of what is held for the surface `id`, until it is dropped.
    public func watch(_ id: Int, _ heard: @escaping () -> Void) {
        watchers[id] = heard
    }

    // Drops what is held and kept for the surface `id`, and its watcher.
    public func drop(_ id: Int) {
        held[id] = nil
        watchers[id] = nil
        generations[id] = nil
        buffers = buffers.filter { $0.key.surface != id }
    }
}
