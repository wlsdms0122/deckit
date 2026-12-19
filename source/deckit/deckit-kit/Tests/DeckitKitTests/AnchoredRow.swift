//
//  AnchoredRow.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// Two views in a row, each marked as an anchor: the first as wide as `state` says, the second 60 wide.
struct AnchoredRow: View {
    // MARK: - Property
    @ObservedObject var state: AnchorWidth

    var body: some View {
        HStack(spacing: 0) {
            Color.clear
                .frame(width: state.width, height: 20)
                .windowAnchor("alpha", mod: "mod-a")
            Color.clear
                .frame(width: 60, height: 20)
                .windowAnchor("beta", mod: "mod-b")
        }
        .frame(width: 200, height: 100, alignment: .topLeading)
    }
}
