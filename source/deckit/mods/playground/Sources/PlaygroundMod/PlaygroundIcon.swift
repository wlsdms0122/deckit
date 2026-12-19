//
//  PlaygroundIcon.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The symbol the kit draws for its icon `name`, at `size`.
struct PlaygroundIcon: View {
    // MARK: - Property
    let name: String
    var size: Double = 13

    var body: some View {
        Image(systemName: DeckitIcon.symbols[name] ?? "questionmark")
            .font(.system(size: size))
    }
}
