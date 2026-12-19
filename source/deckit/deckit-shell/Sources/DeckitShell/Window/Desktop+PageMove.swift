//
//  Desktop+PageMove.swift
//  DeckitShell
//
//  Created by JSilver on 12/18/26.
//

import AppKit
import DeckitWeb

extension Desktop {
    // MARK: - Public
    // The move `move` of the window whose content holds `view`, a page's or a surface's, in its points from the press.
    func move(holding view: NSView, _ move: PageMove) {
        switch move {
        case let .began(pressed):
            self.move(holding: view, .began, by: Point(x: 0, y: 0), pressed: Point(x: pressed.x, y: pressed.y))

        case let .changed(by):
            self.move(holding: view, .changed, by: Point(x: by.x, y: by.y))

        case let .ended(by):
            self.move(holding: view, .ended, by: Point(x: by.x, y: by.y))

        case .doubleClick:
            doubleClick(holding: view)
        }
    }
}
