//
//  MovingBlock.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A red block of 20 points at its mover's place, on white.
struct MovingBlock: View {
    // MARK: - Property
    let mover: BlockMover

    // MARK: - Public
    var body: some View {
        Color(red: 1, green: 0, blue: 0)
            .frame(width: 20, height: 20)
            .offset(x: mover.place)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color.white)
    }
}
