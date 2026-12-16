//
//  WindowDialog.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// The dialogs up in a normal window, laid over the window at its frame: each a shade over its rect and its card where
// Dialog.parts stands its parts, taking the pointer over its rect. It takes the keyboard: Return, Escape, Backspace
// and text go to `keyed(key, text)`, a press to `pressed(point)`, in the window's coordinates.
@MainActor
final class WindowDialog: NSView, StagePage {
    // MARK: - Property
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    var view: NSView { self }
    var inputRegion: [CGRect]?
    let isClosed = false

    var dialogs: [Dialog<Int, Int>] = [] {
        didSet { needsDisplay = true }
    }
    var keyed: (_ key: String?, _ text: String?) -> Void = { _, _ in }
    var pressed: (_ from: Point, _ to: Point) -> Void = { _, _ in }
    private var downs: [String: Point] = [:] // by seat

    // The key codes of the keys a dialog takes by name.
    private static let keys: [UInt16: String] = [36: "Enter", 76: "Enter", 53: "Escape", 51: "Backspace"]

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        for dialog in dialogs {
            NSColor.black.withAlphaComponent(0.2).setFill()
            dialog.rect.cg.fill()
            let parts = dialog.parts
            NSColor.windowBackgroundColor.setFill()
            NSBezierPath(roundedRect: parts.card.cg, xRadius: Layout.radius, yRadius: Layout.radius).fill()
            write(dialog.from, in: parts.from.cg, font: .boldSystemFont(ofSize: 13))
            write(dialog.message, in: parts.message.cg, font: .systemFont(ofSize: 13))
            if let field = parts.field {
                NSColor.textBackgroundColor.setFill()
                NSBezierPath(roundedRect: field.cg, xRadius: 4, yRadius: 4).fill()
                write(dialog.value, in: field.cg.insetBy(dx: 8, dy: 7), font: .systemFont(ofSize: 13))
            }
            for (at, button) in parts.buttons.enumerated() {
                let last = at == parts.buttons.count - 1
                (last ? NSColor.controlAccentColor : NSColor.controlColor).setFill()
                NSBezierPath(roundedRect: button.rect.cg, xRadius: 6, yRadius: 6).fill()
                let (label, colour) = (button.rect.cg.insetBy(dx: 4, dy: 7), last ? NSColor.white : .labelColor)
                write(button.label, in: label, font: .systemFont(ofSize: 13), colour: colour, centred: true)
            }
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let at = convert(point, from: superview)
        guard dialogs.contains(where: { $0.rect.cg.contains(at) }) else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        pointed("down", at: pointOf(event), by: Desktop.local)
    }

    override func mouseUp(with event: NSEvent) {
        pointed("up", at: pointOf(event), by: Desktop.local)
    }

    override func keyDown(with event: NSEvent) {
        if let key = Self.keys[event.keyCode] { return keyed(key, nil) }
        typed(event.characters ?? "")
    }

    // MARK: - Public
    // `text` typed into the dialogs, but line breaks and control characters.
    func typed(_ text: String) {
        let text = text.filter { !$0.isNewline && $0.unicodeScalars.allSatisfy { $0.value >= 32 } }
        if !text.isEmpty { keyed(nil, text) }
    }

    // A press (`down`) or let go (`up`) of the main button of `seat` at `point` from the top left: a press let go is
    // `pressed` from where it went down to where it was let go, each seat's held apart.
    func pointed(_ type: String, at point: Point, by seat: String) {
        if type == "down" { return downs[seat] = point }
        guard type == "up", let down = downs.removeValue(forKey: seat) else { return }
        pressed(down, point)
    }

    // MARK: - Private
    private func pointOf(_ event: NSEvent) -> Point {
        let at = convert(event.locationInWindow, from: nil)
        return Point(x: at.x, y: at.y)
    }

    private func write(
        _ text: String,
        in rect: CGRect,
        font: NSFont,
        colour: NSColor = .labelColor,
        centred: Bool = false
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = centred ? .center : .natural
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: colour, .paragraphStyle: style]
        (text as NSString).draw(in: rect, withAttributes: attributes)
    }
}
