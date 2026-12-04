//
//  MachineFloating.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Windows of the app's own floating over every app's, each holding an overlay window's content, by its id. A frame is
// from the top left of the main display.
@MainActor
public protocol MachineFloating: AnyObject {
    // The window `id` floating at `frame` in front of the others, not given the keyboard by its showing: answers the
    // stage it holds, which its content is laid on.
    func float(_ id: Int, at frame: Rect) -> any DesktopStage
    // The window `id` at `frame`.
    func place(_ id: Int, at frame: Rect)
    // The window `id` in front of the others with the keyboard.
    func focus(_ id: Int)
    // The window `id` closed, the stage it holds with it.
    func sink(_ id: Int)
}
