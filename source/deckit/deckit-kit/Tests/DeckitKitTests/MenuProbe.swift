//
//  MenuProbe.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// A view 80 by 20 that, while `flag` is open, presents the menu of `items` under it, as a menu button does: the same
// presentation at each opening, closed as a row is chosen and run.
struct MenuProbe: View {
    // MARK: - Property
    let flag: OpenFlag
    let items: [MenuItem]
    let id = UUID()

    var body: some View {
        let isOpen = flag.isOpen
        Color.white
            .frame(width: 80, height: 20)
            .anchorPreference(key: Presentations.self, value: .bounds) { anchor in
                guard isOpen else { return [] }
                return [
                    Presentation(
                        id: id,
                        anchor: anchor,
                        content: AnyView(MenuList(name: "Menu", items: items) { item in
                            flag.isOpen = false
                            item.run()
                        }),
                        close: { flag.isOpen = false }
                    )
                ]
            }
    }
}
