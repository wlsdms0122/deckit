//
//  InputMonitor.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// What a person does to a page, handed to that page before the document has it: a key pressed while the page has
// the keyboard, which goes no further when the page answers it took it, and a press of the mouse in it. A key down
// the document did not handle comes to the app again, the same event, which is handed to its page as unhandled, and
// goes no further unless the page answers at once that it did not take it. One put into a page for a seat is handed
// to that page as unhandled with its source and never goes further, so it does not reach what has the window's
// keyboard. Every event of the machine's pointer and keyboard is told to each of `listeners` too, with the page it
// is delivered to.
@MainActor
public final class InputMonitor {
    // MARK: - Property
    // What hears the machine's input.
    public var listeners: [@MainActor (NSEvent, (any HostPage)?) -> Void] = []
    // The latest press of the mouse's button, in any window.
    public private(set) var press: NSEvent?

    private let pageOf: @MainActor (NSView) -> (any HostPage)?
    private var monitor: Any?
    // Each key down handed to a page, to that page, while the event lives.
    private let handed = NSMapTable<NSEvent, AnyObject>(
        keyOptions: [.weakMemory, .objectPointerPersonality],
        valueOptions: .weakMemory
    )
    // Each key down put into a page for a seat, to that page and its source, while the event lives.
    private let put = NSMapTable<NSEvent, PutKey>(
        keyOptions: [.weakMemory, .objectPointerPersonality],
        valueOptions: .strongMemory
    )
    private weak var pressed: (any HostPage)? // the page a button of the machine's pointer is held in

    // MARK: - Initializer
    public init(pageOf: @escaping @MainActor (NSView) -> (any HostPage)?) {
        self.pageOf = pageOf
    }

    // MARK: - Public
    public func start() {
        guard monitor == nil else { return }
        let events: NSEvent.EventTypeMask = [
            .keyDown, .keyUp, .flagsChanged, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp, .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
            .scrollWheel
        ]
        monitor = NSEvent.addLocalMonitorForEvents(matching: events) { event in
            var passed: NSEvent? = event
            MainActor.assumeIsolated {
                if self.took(event) { passed = nil }
            }

            return passed
        }
    }

    // `event` handed to the page it is for, as the app gets it: whether the page took it, so it goes no further.
    public func took(_ event: NSEvent) -> Bool {
        if event.type == .leftMouseDown { press = event }
        switch event.type {
        case .keyDown, .keyUp, .flagsChanged:
            if let key = put.object(forKey: event) {
                put.removeObject(forKey: event)
                let otherwise = key.otherwise
                let taken = key.page?.unhandled(event, from: key.view, source: key.source, otherwise: otherwise)
                if taken != true { otherwise(event) }
                return true
            }
            if let page = handed.object(forKey: event) as? any HostPage {
                handed.removeObject(forKey: event)
                return page.unhandled(event, source: nil)
            }
            let page = (event.window?.firstResponder as? NSView).flatMap(pageOf)
            listeners.forEach { $0(event, page) }
            guard let page, event.type != .flagsChanged else { return false }
            if page.pressed(event) { return true }
            if event.type == .keyDown { handed.setObject(page, forKey: event) }

            return false

        default:
            let presses: [NSEvent.EventType] = [
                .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp
            ]
            guard !listeners.isEmpty || presses.contains(event.type) else { return false }
            let under = event.window?.contentView.flatMap { content in
                content.hitTest(content.convert(event.locationInWindow, from: nil)).flatMap(pageOf)
            }
            tell(pointer: event, in: under)
            if event.type == .leftMouseDown || event.type == .leftMouseUp { under?.pointed(event) }

            return false
        }
    }

    // A key down put into `view` for what `source` names, handed to `page`, known when it comes to the app again: one
    // `page` does not take then goes to `otherwise`.
    public func putting(
        _ event: NSEvent,
        into page: any HostPage,
        from view: NSView? = nil,
        source: String,
        otherwise: @escaping (NSEvent) -> Void = { _ in }
    ) {
        put.setObject(PutKey(page: page, view: view, source: source, otherwise: otherwise), forKey: event)
    }

    // MARK: - Private
    // A move with a button held and the let go that ends it are the page's the button went down in.
    private func tell(pointer event: NSEvent, in under: (any HostPage)?) {
        let downs: [NSEvent.EventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let ups: [NSEvent.EventType] = [.leftMouseUp, .rightMouseUp, .otherMouseUp]
        let drags: [NSEvent.EventType] = [.leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        if downs.contains(event.type), pressed == nil { pressed = under }
        let page = drags.contains(event.type) || ups.contains(event.type) ? pressed ?? under : under
        if ups.contains(event.type) { pressed = nil }
        listeners.forEach { $0(event, page) }
    }
}
