//
//  SurfacePress.swift
//  DeckitShell
//
//  Created by JSilver on 12/18/26.
//

import CoreGraphics

// Where the primary button held on a surface went down: on the screens, from the bottom left of the main one, and in
// the surface, from its top left; `isPut`, a seat's press, is followed in the surface.
struct SurfacePress {
    // MARK: - Property
    let onScreen: CGPoint
    let inView: CGPoint
    let isPut: Bool
}
