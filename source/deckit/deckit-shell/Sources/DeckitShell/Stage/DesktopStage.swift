//
//  DesktopStage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// Where the desktop lays its pages: a stage `size` big, laid bottom to top, heard as it resizes.
@MainActor
public protocol DesktopStage: AnyObject {
    var size: Size { get }
    func lay(_ layers: [Stage.Layer])
    // The page a press at `point` reaches were `layers` what is laid, and the point from that page's top left.
    func hit(_ layers: [Stage.Layer], at point: Point) -> (page: any StagePage, at: Point)?
    // A view in it takes the keyboard of the window it is in only as `mayTake(view, pressed)` lets it.
    func gate(_ mayTake: @escaping (NSView, NSView?) -> Bool)
    @discardableResult
    func whenResized(_ listener: @escaping () -> Void) -> () -> Void
}
