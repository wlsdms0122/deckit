//
//  DragSourceModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

struct DragSourceModifier: ViewModifier {
    // MARK: - Property
    // How far a press travels before it lifts the thing, the page's gesture's slop.
    private static let slop: CGFloat = 4
    private static let liftedOpacity = 0.4
    let carried: DragCarried?
    @Environment(DragArea.self) private var area: DragArea?
    @State private var holding: UUID?

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .opacity(area?.carries(holding) == true ? Self.liftedOpacity : 1)
            .highPriorityGesture(drag, including: carried == nil ? .subviews : .all)
    }

    // MARK: - Private
    private var drag: some Gesture {
        DragGesture(minimumDistance: Self.slop, coordinateSpace: .named(DragArea.space))
            .onChanged { value in
                guard let area, let carried else { return }
                if let holding {
                    area.follow(holding, to: value.location)
                } else {
                    let id = area.lift(carried, at: value.startLocation)
                    area.follow(id, to: value.location)
                    holding = id
                }
            }
            .onEnded { value in
                if let holding { area?.drop(holding, at: value.location) }
                holding = nil
            }
    }
}
