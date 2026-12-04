//
//  Rect+CGRect.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

extension Rect {
    var cg: CGRect { CGRect(x: x, y: y, width: width, height: height) }
}
