//
//  DropTargetModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import Deck
import SwiftUI

struct DropTargetModifier: ViewModifier {
    // MARK: - Property
    let kind: String
    let placeAt: (CGPoint, JSONValue) -> DropPlace?
    let onDrop: (JSONValue, DropPlace) -> Void
    @Environment(DragArea.self) private var area: DragArea?
    @State private var id = UUID()
    @State private var frame = CGRect.zero

    // MARK: - Public
    func body(content: Content) -> some View {
        area?.set(id, DropZone(kind: kind, frame: frame, placeAt: placeAt, onDrop: onDrop))
        return content
            .onGeometryChange(for: CGRect.self) { geometry in
                geometry.frame(in: .named(DragArea.space))
            } action: { now in
                frame = now
            }
            .onDisappear { [area, id] in
                area?.remove(id)
            }
    }
}
