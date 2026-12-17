//
//  PlacedContent.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A presentation's content against the box of what opened it in a room of `room`, where `MenuPlacement` puts it for
// the size it is drawn at.
struct PlacedContent<Content: View>: View {
    // MARK: - Property
    let content: Content
    let box: CGRect
    let gap: Double
    let room: CGSize
    @State private var size: CGSize = .zero

    var body: some View {
        let origin = MenuPlacement.origin(box: box, gap: gap, size: size, room: room)
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .offset(x: origin.x, y: origin.y)
    }
}
