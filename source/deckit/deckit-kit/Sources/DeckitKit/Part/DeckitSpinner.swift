//
//  DeckitSpinner.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A load under way, as `ui.spinner` draws one: a ring `size` on a side in the text's colour, a quarter of it open,
// turning once each `turn` and still where the person asks for less motion. It is not read, as the page's is not.
public struct DeckitSpinner: View {
    // MARK: - Property
    public static let turn: Duration = .milliseconds(750)
    private static let line: Double = 2
    private static let opacity: Double = 0.55

    @Environment(\.accessibilityReduceMotion) private var isReduced
    private let size: Double

    public var body: some View {
        TimelineView(.animation(paused: isReduced)) { timeline in
            ring.rotationEffect(isReduced ? .zero : angle(at: timeline.date))
        }
        .frame(width: size, height: size)
    }

    // MARK: - Initializer
    public init(size: Double = 14) {
        self.size = size
    }

    // MARK: - Public
    // How far the ring has turned at `seconds` from the start of time.
    public static func angle(at seconds: Double) -> Angle {
        let turn = Double(turn.components.attoseconds) / 1e18 + Double(turn.components.seconds)
        return .degrees(seconds.truncatingRemainder(dividingBy: turn) / turn * 360)
    }

    // MARK: - Private
    private var ring: some View {
        Circle()
            .inset(by: Self.line / 2)
            .trim(from: 0, to: 0.75)
            .stroke(.foreground, lineWidth: Self.line)
            .opacity(Self.opacity)
    }

    private func angle(at date: Date) -> Angle {
        Self.angle(at: date.timeIntervalSinceReferenceDate)
    }
}
