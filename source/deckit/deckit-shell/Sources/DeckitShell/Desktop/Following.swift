//
//  Following.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import AppKit

// The host window following a seat, laid on the stage over all of it: a line round the desktop under the host's bar
// and, under the bar's middle, a pill in the seat's colour saying whom it follows and how to return. While it is
// shown it takes every press of the machine's pointer, which ends the following (`onPress`), and the pointer's moves
// (`onMoved`); while laid it has the keyboard, each key down and let go told to `onKey`.
@MainActor
final class Following: NSView, StagePage {
    // MARK: - Property
    // What is drawn: the followed seat's user's name, the name of its colour, and the height of the host's bar.
    struct Shown: Equatable {
        var name: String
        var colour: String
        var bar: Double
    }

    static let height = 22.0 // the pill's
    static let stroke = 2.0 // the line's
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    var view: NSView { self }
    var inputRegion: [CGRect]?
    let isClosed = false
    var shown: Shown? {
        didSet { if shown != oldValue { needsDisplay = true } }
    }
    var onPress: () -> Void = {}
    var onMoved: (Point) -> Void = { _ in }
    var onKey: (_ down: Bool) -> Void = { _ in }

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        guard let shown else { return }
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let look = Token.of(dark: dark)
        let colour = look["--deckit-seat-\(shown.colour)"].flatMap(FrameLook.colourIn) ?? .controlAccentColor
        let background = look["--deckit-background"].flatMap(FrameLook.colourIn) ?? .white
        let inset = Self.stroke / 2
        let line = NSBezierPath(rect: NSRect(x: inset, y: shown.bar + inset, width: bounds.width - Self.stroke,
                                             height: max(0, bounds.height - shown.bar - Self.stroke)))
        line.lineWidth = Self.stroke
        colour.setStroke()
        line.stroke()
        let bold = [NSAttributedString.Key.font: NSFont.systemFont(ofSize: 11, weight: .semibold),
                    .foregroundColor: background]
        let plain = [NSAttributedString.Key.font: NSFont.systemFont(ofSize: 11), .foregroundColor: background]
        let name = NSAttributedString(string: "Following \(shown.name)", attributes: bold)
        let hint = NSAttributedString(string: "Press or type to return", attributes: plain)
        let width = name.size().width + 8 + hint.size().width + 24
        let pill = NSRect(x: (bounds.width - width) / 2, y: shown.bar + 8, width: width, height: Self.height)
        colour.setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        let y = pill.midY - name.size().height / 2
        name.draw(at: NSPoint(x: pill.minX + 12, y: y))
        hint.draw(at: NSPoint(x: pill.minX + 12 + name.size().width + 8, y: y))
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        shown == nil ? nil : super.hitTest(point)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseDown(with event: NSEvent) { onPress() }
    override func rightMouseDown(with event: NSEvent) { onPress() }
    override func otherMouseDown(with event: NSEvent) { onPress() }
    override func mouseMoved(with event: NSEvent) { moved(event) }
    override func mouseDragged(with event: NSEvent) { moved(event) }
    override func keyDown(with event: NSEvent) { onKey(true) }
    override func keyUp(with event: NSEvent) { onKey(false) }

    // MARK: - Private
    private func moved(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onMoved(Point(x: Double(point.x), y: Double(point.y)))
    }
}
