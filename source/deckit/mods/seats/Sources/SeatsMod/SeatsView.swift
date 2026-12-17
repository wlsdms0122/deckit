//
//  SeatsView.swift
//  SeatsMod
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
import DeckitKit

// The Seats view, read as the group `Seats`: a row for each seat, each a button by its name and what is so of it,
// pressed while its seat is followed, its name and what is so of it read as its text. A press follows its seat, or
// ends that where it is followed.
struct SeatsView: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    let board: SeatsBoard

    var body: some View {
        DeckitList(board.rows, key: \.key, role: "presentation") { row in
            Button {
                board.press(row)
            } label: {
                DeckitRow {
                    dot(row)
                } label: {
                    DeckitText(row.name)
                        .foregroundStyle(row.idle ? look.token.muted.color : look.token.text.color)
                    if !row.says.isEmpty {
                        DeckitText(row.says)
                            .foregroundStyle(look.token.muted.color)
                    }
                }
                .read(role: "button", name: row.label, states: [row.following ? "pressed" : "not pressed"])
            }
            .buttonStyle(.plain)
            .padding(.vertical, SeatsModel.gap / 2)
        }
        .padding(.horizontal, SeatsModel.padding)
        .padding(.vertical, SeatsModel.padding - SeatsModel.gap / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .read(role: "group", name: SeatsModel.name)
    }

    // MARK: - Private
    // The seat's colour, a ring where it is idle.
    private func dot(_ row: SeatRow) -> some View {
        let colour = look.token.seats[row.colour]?.color ?? look.token.muted.color
        return Circle()
            .strokeBorder(colour, lineWidth: 2)
            .background(Circle().fill(row.idle ? Color.clear : colour))
            .frame(width: 10, height: 10)
    }
}
