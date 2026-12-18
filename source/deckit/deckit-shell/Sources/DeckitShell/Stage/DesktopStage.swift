//
//  DesktopStage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// Where the desktop lays its pages: a stage `size` big, laid bottom to top, heard as it resizes, and a picture of
// `rect` of it, `scale` pixels a point, as PNG, were `layers` what is laid.
@MainActor
public protocol DesktopStage: AnyObject {
    var size: Size { get }
    // Its top left on the machine's screen, from the main display's top left, or nil while it is in no window.
    var origin: Point? { get }
    func lay(_ layers: [Stage.Layer])
    // The page a press at `point` reaches were `layers` what is laid, and the point from that page's top left.
    func hit(_ layers: [Stage.Layer], at point: Point) -> (page: any StagePage, at: Point)?
    func capture(_ layers: [Stage.Layer], rect: Rect, scale: Double) async throws -> Data
    // A view in it takes the keyboard of the window it is in only as `mayTake(view, pressed)` lets it.
    func gate(_ mayTake: @escaping (NSView, NSView?) -> Bool)
    // Heard at each press of the machine's pointer on it where no page lies, with its point in it.
    func whenPressed(_ listener: @escaping (Point) -> Void)
    @discardableResult
    func whenResized(_ listener: @escaping () -> Void) -> () -> Void
}
