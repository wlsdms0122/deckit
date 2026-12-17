//
//  TrackingGate.swift
//  DeckitWeb
//
//  Created by JSilver on 12/17/26.
//

import AppKit

// What WebKit's own tracking area hears, handed to WebKit only while its page is the one under the pointer. Leaving is
// always handed on, so the page never keeps a pointer that left it.
@MainActor
final class TrackingGate: NSObject {
    // MARK: - Property
    private weak var view: WebPageView?
    private(set) weak var owner: AnyObject?

    // MARK: - Initializer
    init(view: WebPageView, owner: AnyObject) {
        self.view = view
        self.owner = owner
        super.init()
    }

    // MARK: - Lifecycle
    @objc(mouseMoved:)
    func mouseMoved(_ event: NSEvent) {
        guard view?.hears(event) == true else { return }
        hand(#selector(NSResponder.mouseMoved(with:)), event)
    }

    @objc(mouseEntered:)
    func mouseEntered(_ event: NSEvent) {
        guard view?.isUnderPointer(event) == true else { return }
        hand(#selector(NSResponder.mouseEntered(with:)), event)
    }

    @objc(mouseExited:)
    func mouseExited(_ event: NSEvent) {
        hand(#selector(NSResponder.mouseExited(with:)), event)
    }

    @objc(cursorUpdate:)
    func cursorUpdate(_ event: NSEvent) {
        guard view?.isUnderPointer(event) == true else { return }
        hand(#selector(NSResponder.cursorUpdate(with:)), event)
    }

    // MARK: - Public
    func hand(_ selector: Selector, _ event: NSEvent) {
        guard let owner = owner as? NSObject, owner.responds(to: selector) else { return }
        owner.perform(selector, with: event)
    }

    // MARK: - Private
}
