//
//  MachineScreen.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The machine's displays and their appearance. A rect is from the top left of the main display.
@MainActor
public protocol MachineScreen: AnyObject {
    // The area windows may take on each display, the main display's first.
    var areas: [Rect] { get }
    // The area windows may take on the display the pointer is on.
    var pointerArea: Rect { get }
    // Whether the appearance is dark.
    var dark: Bool { get }
    // Whether the app is in front: one of its windows has the keyboard.
    var inFront: Bool { get }
    // Whether the system asks for reduced motion.
    var reducedMotion: Bool { get }

    // `changed()` hears every change of the appearance from now on, given once.
    func appearance(_ changed: @escaping @MainActor () -> Void)
}
