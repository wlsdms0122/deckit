//
//  Motion.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A motion of what is drawn of a window from one frame and opacity to another, by the spring of a role, and how a
// frame is drawn into a rect.
public struct Motion: Sendable {
    // The role a motion plays, each with its spring: what comes on screen, what leaves, what moves on screen, and what
    // follows a press or the pointer.
    public enum Role: String, Sendable, CaseIterable {
        case enter
        case exit
        case move
        case press
    }

    // A spring with damping 1, so it comes to rest without going past where it is going: `response` its period in s,
    // `rest` how much of its way is left when it counts as arrived, where its length ends.
    public struct Spring: Hashable, Sendable {
        // MARK: - Property
        public var response: Double
        public var rest: Double

        // How long in ms the spring takes until what is left of its way is `rest`: (1 + u) e^-u = rest, u = w t, found
        // by halving, as what is left only falls.
        public var length: Double {
            var (low, high) = (0.0, 64.0)
            while high - low > 1e-6 {
                let u = (low + high) / 2
                if (1 + u) * exp(-u) > rest { low = u } else { high = u }
            }
            return Motion.round(high * response / (2 * .pi) * 1000)
        }

        // MARK: - Initializer
        public init(response: Double, rest: Double) {
            self.response = response
            self.rest = rest
        }

        // MARK: - Public
        // The spring of `role`, as the token module has it.
        public static func of(_ role: Role) -> Spring {
            switch role {
            case .enter: Spring(response: 0.2, rest: 0.002)
            case .exit: Spring(response: 0.16, rest: 0.01)
            case .move: Spring(response: 0.19, rest: 0.001)
            case .press: Spring(response: 0.12, rest: 0.01)
            }
        }
    }

    // A part of what is drawn of a window.
    public enum Part: CaseIterable, Sendable {
        case x
        case y
        case width
        case height
        case opacity
    }

    // What a window's frame is drawn with, its rect and its opacity, or the speed of each in units per s.
    public struct Drawn: Hashable, Sendable {
        // MARK: - Property
        public static let zero = Drawn(x: 0, y: 0, width: 0, height: 0, opacity: 0)

        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var opacity: Double

        public subscript(_ part: Part) -> Double {
            get {
                switch part {
                case .x: x
                case .y: y
                case .width: width
                case .height: height
                case .opacity: opacity
                }
            }
            set {
                switch part {
                case .x: x = newValue
                case .y: y = newValue
                case .width: width = newValue
                case .height: height = newValue
                case .opacity: opacity = newValue
                }
            }
        }

        // MARK: - Initializer
        public init(x: Double, y: Double, width: Double, height: Double, opacity: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.opacity = opacity
        }
    }

    // Where a motion has what is drawn at a time: `value` and `velocity` per part, `done` once it lasted its length,
    // `value` then its `to`.
    public struct Sample: Hashable, Sendable {
        public var value: Drawn
        public var velocity: Drawn
        public var done: Bool
    }

    // How a frame is drawn into a rect: what is at p drawn at p * by + (x, y).
    public struct Scale: Hashable, Sendable {
        // MARK: - Property
        public var by: Double
        public var x: Double
        public var y: Double

        // MARK: - Initializer
        public init(by: Double, x: Double, y: Double) {
            self.by = by
            self.x = x
            self.y = y
        }
    }

    private typealias Fall = (away: Double, slope: Double)

    // MARK: - Property
    // How much of its rect a window opens from and closes to, about its middle.
    public static let scale = 0.96
    // What a travel of known px settles to, as the token module's `over` has it: half a px of it, within these.
    private static let rest = (least: 0.0005, most: 0.05)

    public let from: Drawn
    public let to: Drawn
    // The spring's angular frequency.
    public let w: Double
    // When the motion started, in ms.
    public let start: Double
    // How long the motion lasts, in ms.
    public let length: Double
    // Each part's way from `to` at the start, and the slope of its fall.
    private let parts: [Part: Fall]

    // MARK: - Initializer
    private init(from: Drawn, to: Drawn, w: Double, start: Double, length: Double, parts: [Part: Fall]) {
        self.from = from
        self.to = to
        self.w = w
        self.start = start
        self.length = length
        self.parts = parts
    }

    // MARK: - Public
    // A motion of what is drawn from `from` to `to` by the spring of `role`, started at `now` ms with the speed
    // `velocity` per part in units per s, as a motion it cuts short left it: each part is a spring with damping 1, so
    // it comes to rest without passing `to`, its speed towards it held at what that leaves. It lasts as the token
    // module's `over(role, px)` does for the longest way a part of the rect goes, or for the role's own rest where
    // nothing of the rect moves.
    public static func motionOf(from: Drawn, to: Drawn, role: Role, now: Double, velocity: Drawn = .zero) -> Motion {
        let spring = Spring.of(role)
        let w = 2 * .pi / spring.response
        let way = [Part.x, .y, .width, .height].map { abs(to[$0] - from[$0]) }.max() ?? 0
        let rest = way > 0 ? min(rest.most, max(rest.least, 0.5 / way)) : spring.rest
        var parts: [Part: Fall] = [:]
        for part in Part.allCases {
            let away = from[part] - to[part]
            let toward = -sign(away) * velocity[part]
            let speed = away == 0 ? 0 : -sign(away) * min(toward, w * abs(away))
            parts[part] = (away: away, slope: speed + w * away)
        }
        let length = Spring(response: spring.response, rest: rest).length
        return Motion(from: from, to: to, w: w, start: now, length: length, parts: parts)
    }

    // Where `motion` has what is drawn at `now` ms.
    public static func motionAt(_ motion: Motion, _ now: Double) -> Sample {
        let t = max(0, now - motion.start) / 1000
        if t * 1000 >= motion.length { return Sample(value: motion.to, velocity: .zero, done: true) }
        let fall = exp(-motion.w * t)
        var value = Drawn.zero
        var velocity = Drawn.zero
        for part in Part.allCases {
            guard let (away, slope) = motion.parts[part] else { continue }
            value[part] = motion.to[part] + (away + slope * t) * fall
            velocity[part] = (slope - motion.w * (away + slope * t)) * fall
        }
        return Sample(value: value, velocity: velocity, done: false)
    }

    // How `frame` is drawn into `rect`, scaled alike both ways to fit inside `rect` and centred in it; nil where that
    // draws it where it is.
    public static func scaleInto(_ frame: Rect, _ rect: Rect) -> Scale? {
        guard frame.width > 0 && frame.height > 0 else { return nil }
        let fit = min(rect.width / frame.width, rect.height / frame.height)
        let by = max(0.001, round(fit * 10000) / 10000)
        let x = round((rect.x + rect.width / 2 - by * (frame.x + frame.width / 2)) * 100) / 100
        let y = round((rect.y + rect.height / 2 - by * (frame.y + frame.height / 2)) * 100) / 100
        return by == 1 && x == 0 && y == 0 ? nil : Scale(by: by, x: x, y: y)
    }

    // The rect `rect` grown or shrunk by `scale` about its middle.
    public static func scaled(_ rect: Rect, by scale: Double = scale) -> Rect {
        let width = rect.width * scale
        let height = rect.height * scale
        return Rect(
            x: rect.x + (rect.width - width) / 2,
            y: rect.y + (rect.height - height) / 2,
            width: width,
            height: height
        )
    }

    // What is drawn of a window minimized, or coming back, at `opacity` of the way from where it goes: it shows whole
    // until the last third of its way in, and fades through that third.
    public static func lateOpacity(_ opacity: Double) -> Double {
        min(1, max(0, 3 * opacity))
    }

    // MARK: - Private
    // The nearest whole number, a half up.
    private static func round(_ value: Double) -> Double {
        (value + 0.5).rounded(.down)
    }

    private static func sign(_ value: Double) -> Double {
        value > 0 ? 1 : value < 0 ? -1 : 0
    }
}
