//
//  KeyboardGate.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// Which views on the stage may have the keyboard of the window it is in: one within the view the desktop gave it, the
// local seat's key window's content, or one that a press of the machine's pointer went down within. A seat's press
// moves no keyboard, though the page it went into asks for it.
enum KeyboardGate {
    // `parent(view)`: the view `view` is in, nil at the top.
    static func mayTake<View: Equatable>(
        _ view: View,
        given: View?,
        pressed: View?,
        parent: (View) -> View?
    ) -> Bool {
        if let given, isWithin(view, given, parent: parent) { return true }
        guard let pressed else { return false }

        return isWithin(pressed, view, parent: parent)
    }

    // Whether `view` is `outer` or in it.
    private static func isWithin<View: Equatable>(_ view: View, _ outer: View, parent: (View) -> View?) -> Bool {
        var at: View? = view
        while let current = at {
            if current == outer { return true }
            at = parent(current)
        }

        return false
    }
}
