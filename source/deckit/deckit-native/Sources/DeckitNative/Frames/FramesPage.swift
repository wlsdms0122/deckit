//
//  FramesPage.swift
//  DeckitNative
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A page whose process shows its surfaces over the `frames` carrier, or the `layer` carrier over it.
@MainActor
public protocol FramesPage: AnyObject {
    // The carrier of its process now, or of the one last ended; nil before a load or where its port did not check in.
    var frames: Frames? { get }
    // The `layer` carrier of its process now, over `frames`; nil where its process is not given one.
    var layers: Layers? { get }
}
