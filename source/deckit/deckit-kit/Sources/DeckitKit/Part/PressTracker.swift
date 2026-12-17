//
//  PressTracker.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A clear layer that takes the presses of the primary button on it, a first press into a window that is not key and a
// press sent to the window among them, and tells `track` each phase and its point, in its points from its top left.
// With `passesClick`, a press let go within the slop of where it went down is pressed again on what lies under it.
struct PressTracker: NSViewRepresentable {
    // MARK: - Property
    var passesClick = false
    let track: (PressPhase, CGPoint) -> Void

    // MARK: - Public
    func makeNSView(context: Context) -> PressTrackerView {
        PressTrackerView(passesClick: passesClick, track: track)
    }

    func updateNSView(_ view: PressTrackerView, context: Context) {
        view.passesClick = passesClick
        view.track = track
    }
}
