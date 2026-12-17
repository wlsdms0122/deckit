//
//  PressTrackerView.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import AppKit

// A view that takes the primary button's down, dragged and up itself and tells `track` each with its point, in its
// points from its top left. It takes the first press into a window that is not key. Every other event goes on to the
// views that hold it. With `passesClick`, a press let go within the slop of where it went down is sent again, down and
// up, to what lies under it, so a press with no travel stays a press of the view under.
final class PressTrackerView: NSView {
    // MARK: - Property
    // How far a press travels before it is no click, the page's gesture's slop.
    static let slop: CGFloat = 4
    var passesClick: Bool
    var track: (PressPhase, CGPoint) -> Void
    private var start: CGPoint?
    private var isPassing = false

    override var isFlipped: Bool { true }

    // MARK: - Initializer
    init(passesClick: Bool, track: @escaping (PressPhase, CGPoint) -> Void) {
        self.passesClick = passesClick
        self.track = track
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    // MARK: - Public
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !isPassing else { return nil }
        return super.hitTest(point)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        start = point
        track(.down, point)
    }

    override func mouseDragged(with event: NSEvent) {
        track(.dragged, convert(event.locationInWindow, from: nil))
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let travel = start.map { hypot(point.x - $0.x, point.y - $0.y) } ?? .infinity
        start = nil
        track(.up, point)
        guard passesClick, travel <= Self.slop else { return }
        passUnder(event)
    }

    // MARK: - Private
    private func passUnder(_ event: NSEvent) {
        guard let window else { return }
        isPassing = true
        defer { isPassing = false }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let made = NSEvent.mouseEvent(
                with: type,
                location: event.locationInWindow,
                modifierFlags: event.modifierFlags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: event.clickCount,
                pressure: type == .leftMouseDown ? 1 : 0
            ) else { continue }
            window.sendEvent(made)
        }
    }
}
