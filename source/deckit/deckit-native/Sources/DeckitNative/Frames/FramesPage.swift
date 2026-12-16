//
//  FramesPage.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A page whose process sends its surfaces' pixels over the `frames` carrier.
@MainActor
public protocol FramesPage: AnyObject {
    // The carrier of its process now, or of the one last ended; nil before a load or where its port did not check in.
    var frames: Frames? { get }
}
