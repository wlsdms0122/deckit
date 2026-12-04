//
//  Drawing.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What is drawn of each window on a seat's screen, by its motion to where the window is: one the hand holds, and every
// one where all are to be there at once, there at once; any other by the `move` spring from where it is drawn, its
// speed carried over. One opening or coming back is laid whole at its frame and drawn scaled from a little smaller
// about its middle, faded out; one minimized goes back so, after the others, until it is gone. While reduced motion is
// asked each rect is there at once, opening and minimized fading alone; until it is told, all is there at once.
public struct Drawing<ID: Hashable> {
    // MARK: - Property
    // A window as it is drawn: `frame` its rect rounded to the px, or, where its motion scales it, the frame it is laid
    // at with `scale` drawing it into its rect; `opacity` how much of it shows; `leaving` once it is minimized.
    public struct Drawn: Equatable {
        public let id: ID
        public let frame: Rect
        public let opacity: Double
        public let scale: Motion.Scale?
        public let leaving: Bool
    }

    private struct Entry {
        var value: Motion.Drawn
        var velocity = Motion.Drawn.zero
        var motion: Motion?
        var late = false
        var scales = false
        var leaving = false
        var laid: Rect
    }

    // Whether the system asks for reduced motion, or nil until it is told.
    public var reduced: Bool?
    // Whether a motion still runs after the last drawing.
    public private(set) var running = false
    private var entries: [ID: Entry] = [:]
    private var order: [ID] = [] // the ids drawn, in the order they came

    // MARK: - Initializer
    public init() {}

    // MARK: - Public
    // What is drawn at `now` ms of the windows `view` shows, back to front, then of those leaving it; `held` those the
    // hand holds, `atOnce` where every one is there at once.
    public mutating func drawnNow(
        _ view: [(id: ID, frame: Rect)],
        at now: Double,
        held: Set<ID> = [],
        atOnce: Bool = false
    ) -> [Drawn] {
        running = false
        var seen: [Drawn] = []
        for (id, frame) in view {
            let to = Self.drawn(frame, opacity: 1)
            var entry = entries[id] ?? Entry(value: to, laid: frame)
            if entries[id] == nil {
                order.append(id)
                go(&entry, from: Self.drawn(Motion.scaled(frame), opacity: 0), to: to, .enter, now, scales: true)
            } else if entry.leaving {
                step(&entry, now)
                entry.leaving = false
                go(&entry, from: entry.value, to: to, .enter, now, late: true, scales: true)
            } else if !Self.same(entry.motion?.to ?? entry.value, to) {
                step(&entry, now)
                if held.contains(id) || atOnce || reduced != false {
                    settle(&entry, to)
                } else {
                    go(&entry, from: entry.value, to: to, .move, now)
                }
            }
            step(&entry, now)
            entry.laid = frame
            entries[id] = entry
            running = running || entry.motion != nil
            seen.append(drawn(id, entry))
        }
        let shown = Set(view.map(\.id))
        var leaving: [Drawn] = []
        for id in order where !shown.contains(id) {
            guard var entry = entries[id] else { continue }
            if !entry.leaving {
                entry.leaving = true
                let tile = Self.drawn(Motion.scaled(entry.laid), opacity: 0)
                go(&entry, from: entry.value, to: tile, .move, now, late: true, scales: true)
            }
            step(&entry, now)
            entries[id] = entry
            guard entry.motion != nil else { continue }
            running = true
            leaving.append(drawn(id, entry))
        }
        return seen + leaving
    }

    // The window `id` is drawn no more, from where it is gone at once.
    public mutating func forget(_ id: ID) {
        entries[id] = nil
        order.removeAll { $0 == id }
    }

    // MARK: - Private
    // The motion of `entry` from `from` to `to` by the spring of `role`, from the speed it is drawn at now, its opacity
    // seen late (Motion.lateOpacity) where `late`, the window laid at its frame and drawn scaled into its rect where it
    // `scales`; with reduced motion its rect is at `to` at once and its opacity fades by the spring alone.
    private func go(
        _ entry: inout Entry,
        from: Motion.Drawn,
        to: Motion.Drawn,
        _ role: Motion.Role,
        _ now: Double,
        late: Bool = false,
        scales: Bool = false
    ) {
        guard let reduced else { return settle(&entry, to) }
        var start = from
        if reduced {
            start = to
            start.opacity = from.opacity
        }
        entry.late = late && !reduced
        entry.scales = scales
        entry.motion = Motion.motionOf(from: start, to: to, role: role, now: now, velocity: entry.velocity)
        if Self.same(start, to) { settle(&entry, to) }
    }

    private func settle(_ entry: inout Entry, _ to: Motion.Drawn) {
        entry.motion = nil
        entry.scales = false
        entry.value = to
        entry.velocity = .zero
    }

    // `entry` drawn as its motion has it at `now`.
    private func step(_ entry: inout Entry, _ now: Double) {
        guard let motion = entry.motion else { return }
        let sample = Motion.motionAt(motion, now)
        entry.value = sample.value
        entry.velocity = sample.velocity
        if sample.done { entry.motion = nil }
    }

    private func drawn(_ id: ID, _ entry: Entry) -> Drawn {
        let value = entry.value
        let raw = entry.late ? Motion.lateOpacity(value.opacity) : value.opacity
        let opacity = Self.round(min(1, max(0, raw)) * 1000) / 1000
        let rect = Rect(x: value.x, y: value.y, width: value.width, height: value.height)
        if entry.scales, let scale = Motion.scaleInto(entry.laid, rect) {
            return Drawn(id: id, frame: entry.laid, opacity: opacity, scale: scale, leaving: entry.leaving)
        }
        let frame = Rect(
            x: Self.round(value.x),
            y: Self.round(value.y),
            width: max(0, Self.round(value.width)),
            height: max(0, Self.round(value.height))
        )
        return Drawn(id: id, frame: frame, opacity: opacity, scale: nil, leaving: entry.leaving)
    }

    private static func drawn(_ rect: Rect, opacity: Double) -> Motion.Drawn {
        Motion.Drawn(x: rect.x, y: rect.y, width: rect.width, height: rect.height, opacity: opacity)
    }

    private static func same(_ one: Motion.Drawn, _ other: Motion.Drawn) -> Bool {
        Motion.Part.allCases.allSatisfy { abs(one[$0] - other[$0]) < 0.001 }
    }

    // The nearest whole number, a half up.
    private static func round(_ value: Double) -> Double {
        (value + 0.5).rounded(.down)
    }
}
