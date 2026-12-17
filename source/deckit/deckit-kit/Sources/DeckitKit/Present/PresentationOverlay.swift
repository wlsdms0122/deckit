//
//  PresentationOverlay.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The presentations a window's content opens, drawn in its overlay rather than in the content: `placed` as the
// content last placed them, `origin` where the overlay is laid from the content's top left. `onPlaced` hears each
// change of what is placed, `onDrawn` the rects the overlay draws them in.
@MainActor
final class PresentationOverlay: ObservableObject {
    // MARK: - Property
    @Published private(set) var placed: [PlacedPresentation] = []
    @Published private(set) var origin: CGPoint = .zero
    var onPlaced: (([PlacedPresentation]) -> Void)?
    var onDrawn: (([CGRect]) -> Void)?

    // MARK: - Public
    func place(_ placed: [PlacedPresentation]) {
        self.placed = placed
        onPlaced?(placed)
    }

    func lay(at origin: CGPoint) {
        guard origin != self.origin else { return }
        self.origin = origin
    }

    func drew(_ regions: [CGRect]) {
        onDrawn?(regions)
    }
}
