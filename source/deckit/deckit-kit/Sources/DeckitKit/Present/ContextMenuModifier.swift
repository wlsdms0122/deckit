//
//  ContextMenuModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The menu of a view, opened at a press of the secondary button on it, a seat's too, at `opening` or where the press
// fell, with the items `items` gives then, read as a `menu` of `menuitem`s: a press on an item runs it and closes the
// menu, as a press outside it, a second secondary press or Escape does. Nothing opens where `items` gives none.
struct ContextMenuModifier: ViewModifier {
    // MARK: - Property
    let items: () -> [MenuItem]
    let opening: CGPoint?
    @State private var id = UUID()
    @State private var point: CGPoint?
    @State private var shown: [MenuItem] = []

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .overlay(SecondaryClick { place in open(at: place) })
            .overlay(alignment: .topLeading) {
                Color.clear
                    .frame(width: 0, height: 0)
                    .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                        guard point != nil else { return [] }
                        return [
                            Presentation(
                                id: id,
                                anchor: anchor,
                                content: AnyView(MenuList(name: "", items: shown) { item in
                                    point = nil
                                    item.run()
                                }),
                                close: { point = nil },
                                gap: 0
                            )
                        ]
                    }
                    .padding(.leading, point?.x ?? 0)
                    .padding(.top, max(point?.y ?? 0, 0))
                    .allowsHitTesting(false)
            }
    }

    // MARK: - Private
    private func open(at place: CGPoint) {
        guard point == nil else {
            point = nil
            return
        }
        let listed = items()
        guard !listed.isEmpty else { return }
        shown = listed
        point = opening ?? place
    }
}
