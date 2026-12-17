//
//  PageMove.swift
//  DeckitWeb
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A move of the window a mod's page is shown in, by a press of the page's drag regions (deckit-electron/model/drag.js):
// it begins pressed at `pressed`, from the page's top left, follows the pointer `by` from the press, changed while the
// button is held and ended as it is let go; a second press of a double click is the title bar's.
public enum PageMove: Equatable, Sendable {
    case began(pressed: CGPoint)
    case changed(by: CGPoint)
    case ended(by: CGPoint)
    case doubleClick
}
