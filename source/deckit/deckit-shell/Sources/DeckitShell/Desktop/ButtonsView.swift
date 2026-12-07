//
//  ButtonsView.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

final class ButtonsView: NSView {
    // MARK: - Property
    override var isFlipped: Bool { true }
    var region: [CGRect]?
    var key = false
    private let id: Int
    private let bar: Layout.Bar
    private weak var hand: (any FrameHand)?
    private var downs: [String: Layout.Button] = [:] // by seat

    private static let colours: [Layout.Button: NSColor] = [
        .close: .systemRed,
        .minimize: .systemYellow,
        .zoom: .systemGreen
    ]

    // MARK: - Initializer
    init(id: Int, bar: Layout.Bar, hand: any FrameHand) {
        self.id = id
        self.bar = bar
        self.hand = hand
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle
    override func draw(_ dirtyRect: NSRect) {
        for (button, rect) in Layout.buttonsOf(bar) {
            let acts = key && bar.enabled[button] == true
            (acts ? Self.colours[button] ?? .systemGray : NSColor.tertiaryLabelColor).setFill()
            NSBezierPath(ovalIn: rect.cg).fill()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let at = convert(point, from: superview)
        guard bounds.contains(at), region.map({ $0.contains { $0.contains(at) } }) ?? true else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        hand?.machinePointed(id, at: pointOf(event))
        pointed("down", at: pointOf(event), by: Desktop.local)
    }

    override func mouseUp(with event: NSEvent) {
        hand?.machinePointed(id, at: pointOf(event))
        pointed("up", at: pointOf(event), by: Desktop.local)
    }

    // MARK: - Public
    // A press (`down`) or let go (`up`) of the main button of `seat` at `point` from the top left: let go on the
    // button the seat pressed, it clicks it.
    func pointed(_ type: String, at point: Point, by seat: String) {
        let button = Layout.buttonsOf(bar).first { $0.rect.contains(point) }?.button
        if type == "down" { return downs[seat] = button }
        guard type == "up", let down = downs.removeValue(forKey: seat), button == down else { return }
        hand?.click(id, down, by: seat)
    }

    // MARK: - Private
    private func pointOf(_ event: NSEvent) -> Point {
        let at = convert(event.locationInWindow, from: nil)
        return Point(x: at.x, y: at.y)
    }
}
