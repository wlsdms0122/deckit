//
//  ReadPart.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import CoreGraphics

// A part of a surface's content the kit reads: `number` its own for as long as it is shown, its role, name and state
// words as a seat reads them, its frame in the surface's points from its top left, and the number of the marked part
// it is held in, nil for none. `focused` where it is a pressable part that holds its window's focus. `clip` is where
// the scrollers holding it show their content, in the same points, nil where none holds it.
struct ReadPart: Equatable {
    // MARK: - Property
    var number: Int
    let role: String
    let name: String
    let states: [String]
    let frame: CGRect
    var parent: Int?
    var focused = false
    var clip: CGRect?
}
