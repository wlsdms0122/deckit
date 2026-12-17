//
//  SeatRows.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import DeckitKit

// The kit's list `Seats`, 110 points wide at (280, 50), of a row for each of Ada and Lin, as the Seats screen draws
// its seats: each a button by its name, Ada's row chosen and pressed, Lin's not.
struct SeatRows: View {
    // MARK: - Property
    private static let seats = ["Ada", "Lin"]
    private static let chosen = "Ada"

    var body: some View {
        DeckitList(Self.seats, key: \.self, name: "Seats") { seat in
            let chosen = seat == Self.chosen
            DeckitRow(active: chosen) {
                Text(seat)
            }
            .read(role: "button", name: seat, states: [chosen ? "pressed" : "not pressed"])
        }
        .frame(width: 110)
        .padding(.leading, 280)
        .padding(.top, 50)
    }
}
