//
//  WebPageView.swift
//  DeckitWeb
//
//  Created by JSilver on 10/30/26.
//

import AppKit
import WebKit

// A web page's WKWebView, which tells when it takes the keyboard, may take it only as it is given it or pressed unless
// it `takesKeyboard` as its document focuses an element, keeps the files of the drop last performed on it, undoes and
// redoes its own edits and no other page's, takes the pointer only inside its `inputRegion` while it has one, and
// hears the pointer only where it is the page under it, in a key window of an app that is not active too
// (PointerRelay). WebKit tracks the pointer through tracking areas of its own, whose owner hears every move, which
// each page is given behind a gate (TrackingGate), so a page under another does not answer the moves too and set its
// own cursor.
@MainActor
final class WebPageView: WKWebView {
    // MARK: - Property
    var onFocus: (() -> Void)?
    // Told as it takes the keyboard back neither pressed nor given it, as its window hands it back.
    var onRegain: (() -> Void)?
    var takesKeyboard = true
    var clearWhileBlank = false // drawing nothing where the document does not until it commits its first page
    var inputRegion: [CGRect]? // the rects that take the pointer, from its top left; nil, all of it
    private var given = false // whether the keyboard is being handed to it
    private var isPut = false // whether a seat's pointer event is being handed to it
    // Told as a drag the page began (drags()) follows the pointer and is let go.
    var onMove: ((PageMove) -> Void)?
    private var press: (onScreen: NSPoint, inView: NSPoint)? // where the left button held went down
    private var dragging = false // whether the press drags its window
    private(set) var droppedFiles: [URL] = []
    private lazy var relay = PointerRelay(view: self)
    private var relayed: NSTrackingArea?
    private var covered = false // whether the pointer has left it for a page laid over it
    private var gated: [ObjectIdentifier: (area: NSTrackingArea, gate: TrackingGate)] = [:] // WebKit's area -> its gate
    // The edits WebKit registers, the view's alone: every page in a window would otherwise share the window's.
    private let undos = UndoManager()
    override var undoManager: UndoManager? { undos }

    // MARK: - Initializer
    // MARK: - Lifecycle
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let relayed { removeTrackingArea(relayed) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: relay)
        addTrackingArea(area)
        relayed = area
    }

    override func addTrackingArea(_ trackingArea: NSTrackingArea) {
        guard let owner = trackingArea.owner, owner !== self, !(owner is PointerRelay) else {
            return super.addTrackingArea(trackingArea)
        }
        let gate = TrackingGate(view: self, owner: owner)
        let area = NSTrackingArea(
            rect: trackingArea.rect,
            options: trackingArea.options,
            owner: gate,
            userInfo: trackingArea.userInfo
        )
        gated[ObjectIdentifier(trackingArea)] = (area, gate)
        super.addTrackingArea(area)
    }

    override func removeTrackingArea(_ trackingArea: NSTrackingArea) {
        super.removeTrackingArea(gated.removeValue(forKey: ObjectIdentifier(trackingArea))?.area ?? trackingArea)
    }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { onFocus?() }
        if became, !given, !isPut, !isPressed() { onRegain?() }

        return became
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL] ?? []
        droppedFiles = files.map { ($0.filePathURL ?? $0 as URL) }

        return super.performDragOperation(sender)
    }

    // WebKit asks the machine's input method of each pointer event in editable content and makes the page's event
    // once that answers, which an input method does later. A seat's pointer event does not concern the machine's
    // input method, so there is none to ask while one is handed, and the page's event is made at once.
    override var inputContext: NSTextInputContext? {
        isPut ? nil : super.inputContext
    }

    // Outside its input region a press, a move and a scroll go to what is under it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        if let inputRegion {
            let local = convert(point, from: superview)
            let at = CGPoint(x: local.x, y: isFlipped ? local.y : bounds.height - local.y)
            guard inputRegion.contains(where: { $0.contains(at) }) else { return nil }
        }

        return super.hitTest(point)
    }

    // The undo and the redo of the app's menu, which would otherwise be the window's, done on the view's own edits.
    @objc func undo(_ sender: Any?) {
        undos.undo()
    }

    @objc func redo(_ sender: Any?) {
        undos.redo()
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(undo(_:)): undos.canUndo
        case #selector(redo(_:)): undos.canRedo
        default: super.validateUserInterfaceItem(item)
        }
    }

    override func mouseDown(with event: NSEvent) {
        press = (onScreen(event), convert(event.locationInWindow, from: nil))
        dragging = false
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        super.mouseDragged(with: event)
        guard dragging else { return }
        onMove?(.changed(by: moved(to: event)))
    }

    override func mouseUp(with event: NSEvent) {
        super.mouseUp(with: event)
        defer {
            press = nil
            dragging = false
        }
        guard dragging else { return }
        onMove?(.ended(by: moved(to: event)))
    }

    override func cursorUpdate(with event: NSEvent) {
        guard isUnderPointer(event) else { return }
        super.cursorUpdate(with: event)
    }

    // MARK: - Public
    // The press the left button holds drags the window the page is in, as the page tells: told begun where it went
    // down, then as it follows the pointer. Nothing where no press is held. Whether it drags.
    @discardableResult
    func drags() -> Bool {
        guard let press, !dragging else { return dragging }
        dragging = true
        onMove?(.began(pressed: press.inView))
        return true
    }

    // Whether `responder` may have the keyboard of the window it is in: anything but a page that may not take it now.
    static func mayTake(_ responder: NSResponder?) -> Bool {
        guard let page = responder as? WebPageView else { return true }

        return page.takesKeyboard || page.given || page.isPressed()
    }

    // The keyboard handed to it, in its window.
    func take() {
        given = true
        window?.makeFirstResponder(self)
        given = false
    }

    // A seat's pointer event handed to it by `work`, made into the page's before `work` ends.
    func put(_ work: () -> Void) {
        isPut = true
        defer { isPut = false }
        work()
    }

    // A move put into it for a seat, whose pointer is not the one the window hit tests for.
    func moved(put event: NSEvent) {
        covered = false
        track(event)
    }

    // A move of the machine's pointer the page's tracking did not hear, handed to it where it is the page under it.
    func moved(relayed event: NSEvent) {
        guard hears(event) else { return }
        track(event)
    }

    // Whether a move of the pointer is this page's, the one under it; once it is not, the pointer has left it.
    func hears(_ event: NSEvent) -> Bool {
        guard isUnderPointer(event) else {
            leave(event)
            return false
        }
        covered = false

        return true
    }

    func isUnderPointer(_ event: NSEvent) -> Bool {
        guard let content = window?.contentView,
            let hit = content.hitTest(content.convert(event.locationInWindow, from: nil))
        else {
            return false
        }

        return hit.isDescendant(of: self)
    }

    // MARK: - Private
    // How far the pointer of `event` is from the press, rightward and down: a seat's point, put from the page's top
    // left as it was pressed, in the view; the system's, on the screens, as the window and the view move with the drag.
    private func moved(to event: NSEvent) -> CGPoint {
        guard let press else { return .zero }
        guard isPut else {
            let point = onScreen(event)
            return CGPoint(x: point.x - press.onScreen.x, y: press.onScreen.y - point.y)
        }
        let point = convert(event.locationInWindow, from: nil)
        return CGPoint(x: point.x - press.inView.x, y: point.y - press.inView.y)
    }

    // Where the pointer of `event` is on the screens, from the bottom left of the main one.
    private func onScreen(_ event: NSEvent) -> NSPoint {
        window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
    }

    // Whether the event under way is a press of the mouse on it.
    private func isPressed() -> Bool {
        guard let event = NSApp.currentEvent, event.window === window,
            [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type)
        else {
            return false
        }

        return isUnderPointer(event)
    }

    // Once a page comes over it, the pointer moves off it, so nothing stays hovered under that page.
    private func leave(_ event: NSEvent) {
        guard !covered else { return }
        covered = true
        guard let outside = NSEvent.mouseEvent(
            with: .mouseMoved,
            location: convert(CGPoint(x: bounds.minX - 1, y: bounds.midY), to: nil),
            modifierFlags: event.modifierFlags,
            timestamp: event.timestamp,
            windowNumber: event.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 0,
            pressure: 0
        ) else {
            return
        }
        track(outside)
    }

    // A move handed to WebKit, by the owner of its tracking areas: one on the page as a move, one off it as the
    // pointer leaving, which WebKit takes at any point.
    private func track(_ move: NSEvent) {
        let inside = bounds.contains(convert(move.locationInWindow, from: nil))
        let selector = inside ? #selector(NSResponder.mouseMoved(with:)) : #selector(NSResponder.mouseExited(with:))
        guard let event = inside ? move : NSEvent.enterExitEvent(
            with: .mouseExited,
            location: move.locationInWindow,
            modifierFlags: move.modifierFlags,
            timestamp: move.timestamp,
            windowNumber: move.windowNumber,
            context: nil,
            eventNumber: 0,
            trackingNumber: 0,
            userData: nil
        ) else {
            return
        }
        var gates: [ObjectIdentifier: TrackingGate] = [:]
        for (_, gate) in gated.values {
            if let owner = gate.owner { gates[ObjectIdentifier(owner)] = gate }
        }
        for gate in gates.values { gate.hand(selector, event) }
    }
}
