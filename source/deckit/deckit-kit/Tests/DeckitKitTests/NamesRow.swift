//
//  NamesRow.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// A toolbar of a button for each name its board holds, laid anew as the board changes.
struct NamesRow: View {
    // MARK: - Property
    @ObservedObject var board: NamesBoard

    var body: some View {
        HStack(spacing: 10) {
            ForEach(board.names, id: \.self) { name in
                Color.white
                    .frame(width: 40, height: 20)
                    .read(role: "button", name: name)
            }
        }
        .read(role: "toolbar", name: "Bar")
    }
}
