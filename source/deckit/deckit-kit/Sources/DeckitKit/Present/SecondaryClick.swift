//
//  SecondaryClick.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A clear layer that tells `press` where a press of the secondary button fell on it, in its points from its top
// left, and lets every other event through.
struct SecondaryClick: NSViewRepresentable {
    // MARK: - Property
    let press: (CGPoint) -> Void

    // MARK: - Public
    func makeNSView(context: Context) -> SecondaryClickView {
        SecondaryClickView(press: press)
    }

    func updateNSView(_ view: SecondaryClickView, context: Context) {
        view.press = press
    }
}
