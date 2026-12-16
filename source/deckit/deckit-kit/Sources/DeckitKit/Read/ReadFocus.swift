//
//  ReadFocus.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// What has a surface's focus: the number of the innermost part it is in and, where that is a field edited by a text
// editor, what is selected in the editor's text, counted as a page's field counts its value, where its caret is drawn
// and the rects what is selected is drawn at, one a line, in the surface's points.
struct ReadFocus {
    // MARK: - Property
    let number: Int
    let selection: NSRange?
    let caret: CGRect?
    let selected: [CGRect]
}
