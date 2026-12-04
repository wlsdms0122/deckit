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
    private var down: Layout.Button?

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
        down = buttonAt(event)
    }

    override func mouseUp(with event: NSEvent) {
        guard let button = down, buttonAt(event) == button else { return }
        down = nil
        hand?.click(id, button)
    }

    // MARK: - Private
    private func buttonAt(_ event: NSEvent) -> Layout.Button? {
        let at = convert(event.locationInWindow, from: nil)
        return Layout.buttonsOf(bar).first { $0.rect.contains(Point(x: at.x, y: at.y)) }?.button
    }
}
