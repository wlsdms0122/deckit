//
//  WindowButtons.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit

// A normal window's buttons, laid over its content at the window's top left: close, minimize and zoom where the bar
// stands them (Layout.buttonsOf), coloured where they act and the window is key, grey otherwise. A press let go on a
// button clicks it (`hand`).
@MainActor
final class WindowButtons: StagePage {
    // MARK: - Property
    var view: NSView { buttonsView }
    var inputRegion: [CGRect]? {
        get { buttonsView.region }
        set { buttonsView.region = newValue }
    }
    private(set) var isClosed = false
    private let buttonsView: ButtonsView

    // MARK: - Initializer
    init(_ id: Int, bar: Layout.Bar, hand: any FrameHand) {
        buttonsView = ButtonsView(id: id, bar: bar, hand: hand)
    }

    // MARK: - Public
    // The room the buttons take from the window's top left, and where each takes a press.
    static func roomOf(_ bar: Layout.Bar) -> (size: Size, input: [Rect]) {
        let rooms = Layout.buttonsOf(bar).map(\.rect)
        let width = (rooms.last.map { $0.x + $0.width } ?? 0)
        return (Size(width: width, height: bar.y + Layout.buttonSize), rooms)
    }

    func draw(key: Bool) {
        guard buttonsView.key != key else { return }
        buttonsView.key = key
        buttonsView.needsDisplay = true
    }

    // A press or let go of the main button of `seat` on them (ButtonsView.pointed).
    func pointed(_ type: String, at point: Point, by seat: String) {
        buttonsView.pointed(type, at: point, by: seat)
    }

    func close() {
        isClosed = true
    }
}
