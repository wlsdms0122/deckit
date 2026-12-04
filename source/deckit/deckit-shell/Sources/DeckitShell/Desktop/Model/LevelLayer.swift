//
//  LevelLayer.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// A layer laid at a level, with where it takes the pointer, or nil where it says nothing of it.
public protocol LevelLayer {
    var input: [Rect]? { get set }
}
