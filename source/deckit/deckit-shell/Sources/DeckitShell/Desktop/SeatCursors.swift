//
//  SeatCursors.swift
//  DeckitShell
//
//  Created by JSilver on 12/5/26.
//

import AppKit

// The seats' cursors, laid on the stage over all of it, taking no pointer: each an arrow in its seat's colour at its
// point, its name beside it while it shows, and, while it holds a press, a ring where the press began and the line of
// the drag from it to the arrow; nothing of it inside what covers it, and nothing at all where it is under nil.
@MainActor
final class SeatCursors: NSView, StagePage {
    // MARK: - Property
    override var isFlipped: Bool { true }
    var view: NSView { self }
    var inputRegion: [CGRect]?
    let isClosed = false
    var cursors: [SeatCursor] = [] {
        didSet { if cursors != oldValue { needsDisplay = true } }
    }

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let look = Token.of(dark: dark)
        for one in cursors {
            guard let under = one.under else { continue }
            let colour = look["--deckit-seat-\(one.colour)"].flatMap(FrameLook.colourIn) ?? .controlAccentColor
            NSGraphicsContext.saveGraphicsState()
            for cover in under {
                let cut = NSBezierPath(rect: bounds)
                let rect = NSRect(x: cover.x, y: cover.y, width: cover.width, height: cover.height)
                cut.append(NSBezierPath(roundedRect: rect, xRadius: cover.radius, yRadius: cover.radius))
                cut.windingRule = .evenOdd
                cut.addClip()
            }
            if let press = one.press { Self.drawPress(from: press, to: one.at, colour) }
            Self.drawArrow(at: one.at, colour)
            if one.named { Self.drawName(one.name, at: one.at, colour) }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    // MARK: - Private
    // An arrow `Marks.mark` across and down from its tip at `point`, rimmed in white.
    private static func drawArrow(at point: Point, _ colour: NSColor) {
        let scale = Marks.mark / 16
        let tip = [(0.0, 0.0), (0, 14), (3.5, 10.5), (6.5, 16), (9, 15), (6.2, 9.6), (11, 9.6)]
        let arrow = NSBezierPath()
        for (index, (x, y)) in tip.enumerated() {
            let at = NSPoint(x: point.x + x * scale, y: point.y + y * scale)
            if index == 0 { arrow.move(to: at) } else { arrow.line(to: at) }
        }
        arrow.close()
        arrow.lineJoinStyle = .round
        colour.setFill()
        arrow.fill()
        NSColor.white.setStroke()
        arrow.lineWidth = 1
        arrow.stroke()
    }

    // The seat's name on a pill of its colour, right of the arrow and under its tip.
    private static func drawName(_ name: String, at point: Point, _ colour: NSColor) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white
        ]
        let text = NSAttributedString(string: name, attributes: attributes)
        let size = text.size()
        let pill = NSRect(x: point.x + Marks.mark * 0.75, y: point.y + Marks.mark, width: size.width + 12,
                          height: size.height + 4)
        colour.setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        text.draw(at: NSPoint(x: pill.minX + 6, y: pill.minY + 2))
    }

    // A ring where the press began and the line of the drag from it to `to`.
    private static func drawPress(from: Point, to: Point, _ colour: NSColor) {
        let ring = NSBezierPath(ovalIn: NSRect(x: from.x - 8, y: from.y - 8, width: 16, height: 16))
        let drag = NSBezierPath()
        drag.move(to: NSPoint(x: from.x, y: from.y))
        drag.line(to: NSPoint(x: to.x, y: to.y))
        colour.setStroke()
        ring.lineWidth = 2
        ring.stroke()
        drag.lineWidth = 2
        drag.stroke()
    }
}
