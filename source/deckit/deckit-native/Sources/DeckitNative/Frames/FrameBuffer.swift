//
//  FrameBuffer.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A buffer of a native process's surface: the surface id, the generation and the index in it.
struct FrameBuffer: Hashable {
    let surface: Int
    let generation: UInt64
    let index: Int
}
