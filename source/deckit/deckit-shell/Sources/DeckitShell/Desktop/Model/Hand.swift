//
//  Hand.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a seat's hand holds at the desktop: while a button is held, the window and the page it went down in and that
// page's top left on the desktop as it did; the window and the page the seat's keys go to, those it pressed last; and
// its pointer: the point it is at, nil while nowhere yet, when it last did something on the desktop's clock, the
// buttons it holds, and the point the press it holds began at.
struct Hand<Window: Equatable, Page> {
    var down: (window: Window, page: Page, origin: Point)?
    var keys: (window: Window, page: Page)?
    var pointer: Point?
    var acted: Double?
    var buttons: [Int] = []
    var press: Point?
}
