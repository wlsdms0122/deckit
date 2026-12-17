//
//  DragSourceModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

struct DragSourceModifier: ViewModifier {
    // MARK: - Property
    private static let liftedOpacity = 0.4
    let carried: DragCarried?
    @Environment(DragArea.self) private var area: DragArea?
    @State private var origin = CGPoint.zero
    @State private var start: CGPoint?
    @State private var holding: UUID?

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .opacity(area?.carries(holding) == true ? Self.liftedOpacity : 1)
            .onGeometryChange(for: CGPoint.self) { geometry in
                geometry.frame(in: .named(DragArea.space)).origin
            } action: { now in
                origin = now
            }
            .overlay {
                if carried != nil {
                    PressTracker(passesClick: true) { phase, point in
                        track(phase, at: CGPoint(x: origin.x + point.x, y: origin.y + point.y))
                    }
                }
            }
    }

    // MARK: - Private
    // Lifts the thing once the press travels past the slop, follows it while held, and drops it where it lets go.
    private func track(_ phase: PressPhase, at point: CGPoint) {
        guard let area, let carried else { return }
        switch phase {
        case .down:
            start = point
            holding = nil

        case .dragged:
            if let holding {
                area.follow(holding, to: point)
            } else if let start, hypot(point.x - start.x, point.y - start.y) > PressTrackerView.slop {
                let id = area.lift(carried, at: start)
                area.follow(id, to: point)
                holding = id
            }

        case .up:
            if let holding { area.drop(holding, at: point) }
            start = nil
            holding = nil
        }
    }
}
