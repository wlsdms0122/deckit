//
//  AnchoredMenuModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// The menu of `items` open under the view's bounds while `isPresented`, as `ui.menu` opens one under an anchor: the
// surface's presentation layer draws it, under the view or above it where it does not fit, and it closes as a row is
// run or a press falls outside it.
struct AnchoredMenuModifier: ViewModifier {
    // MARK: - Property
    @Binding var isPresented: Bool
    let items: [MenuItem]
    @State private var id = UUID()

    // MARK: - Public
    func body(content: Content) -> some View {
        content.overlay {
            Color.clear
                .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                    guard isPresented else { return [] }
                    return [
                        Presentation(
                            id: id,
                            anchor: anchor,
                            content: AnyView(MenuList(name: "", items: items) { item in
                                isPresented = false
                                item.run()
                            }),
                            close: { isPresented = false }
                        )
                    ]
                }
                .allowsHitTesting(false)
        }
    }
}
