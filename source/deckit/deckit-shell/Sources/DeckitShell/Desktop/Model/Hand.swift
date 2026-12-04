//
//  Hand.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// What a seat's hand holds at the desktop: while a button is held, the window and the page it went down in and that
// page's top left on the desktop as it did; and the window and the page the seat's keys go to, those it pressed last.
struct Hand<Window: Equatable, Page> {
    var down: (window: Window, page: Page, origin: Point)?
    var keys: (window: Window, page: Page)?
}
