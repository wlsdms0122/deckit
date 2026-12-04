//
//  Level.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// The levels of the desktop's stage, bottom to top. What is laid there is each level's layers in this order, a level's
// own in the order they are given: `pages`, the mods' pages with a window here; `backdrop`; `windows`, each window's
// frame, content, children and buttons, in a seat's order; `glass`, the materials under what the desktop's page draws
// as glass; `desktop`, the desktop's page; `panels`, the panel windows at an edge with their children; `views`, the
// panel windows under an anchor or at a place with theirs; `overlays`, what each page laid under them presents over
// itself, which is made from those layers and given as no part; `cursors`, the seats' cursors, over everything.
public enum Level: String, CaseIterable, Sendable {
    case pages
    case backdrop
    case windows
    case glass
    case desktop
    case panels
    case views
    case overlays
    case cursors
}
