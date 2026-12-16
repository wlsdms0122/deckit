//
//  FrameNoteKind.swift
//  DeckitWire
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// What a frame note tells: a buffer, its IOSurface's port along, or a frame ready in a buffer.
public enum FrameNoteKind: UInt64, Sendable {
    case buffer = 1
    case ready = 2
}
