//
//  HostPage.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A page laid in the host window, as the input monitor hands it what a person does. `source` names whom an event
// was put in for, nil for the machine's.
@MainActor
public protocol HostPage: AnyObject {
    // A key pressed while the page has the keyboard, before the document has it: whether the page took it.
    func pressed(_ event: NSEvent) -> Bool
    // A key down the document did not handle: whether the page took it.
    func unhandled(_ event: NSEvent, source: String?) -> Bool
    // A key down put for `source` into `view` that the document did not handle, given to `otherwise` where nothing
    // takes it, now or later: whether the page took it, or will answer.
    func unhandled(
        _ event: NSEvent,
        from view: NSView?,
        source: String,
        otherwise: @escaping (NSEvent) -> Void
    ) -> Bool
    // A press or a let go of the mouse's button in the page.
    func pointed(_ event: NSEvent)
}

extension HostPage {
    // MARK: - Public
    public func unhandled(
        _ event: NSEvent,
        from view: NSView?,
        source: String,
        otherwise: @escaping (NSEvent) -> Void
    ) -> Bool {
        unhandled(event, source: source)
    }
}
