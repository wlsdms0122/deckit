//
//  DragTests.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import Foundation
import Testing

// The kit's drag, as the page's gesture and drag play it: a press with no travel past the slop is a click; past it,
// the label is carried and read as text until the press lets go, landing on a place that does not stay; on no
// place, on the place it stays in, or once Escape is pressed, nothing is dropped.
@Suite("Drag")
@MainActor
struct DragTests {
    // MARK: - Property
    private static let row = CGPoint(x: 20, y: 15)

    // MARK: - Public
    @Test("a press with no travel past the slop is a click, nothing lifted")
    func click() {
        let probe = DragProbe()
        defer { probe.close() }
        probe.press([Self.row, CGPoint(x: 22, y: 16)])
        #expect(probe.clicks == 1)
        #expect(probe.drops.isEmpty)
        #expect(probe.texts().isEmpty)
    }

    @Test("a press past the slop lifts the label, read as text, and drops on the place let go on")
    func drop() {
        let probe = DragProbe()
        defer { probe.close() }
        probe.press([Self.row, CGPoint(x: 20, y: 25), CGPoint(x: 20, y: 40), CGPoint(x: 20, y: 45)], holding: true)
        #expect(probe.texts() == ["Notes"])
        probe.letGo(at: CGPoint(x: 20, y: 45))
        #expect(probe.drops == ["w1 work"])
        #expect(probe.clicks == 0)
        #expect(probe.texts().isEmpty)
    }

    @Test("let go on no place or on the place it stays in, the label goes back with nothing dropped")
    func noPlace() {
        let probe = DragProbe()
        defer { probe.close() }
        probe.press([Self.row, CGPoint(x: 20, y: 50), CGPoint(x: 20, y: 90)])
        probe.press([Self.row, CGPoint(x: 20, y: 50), CGPoint(x: 20, y: 70)])
        #expect(probe.drops.isEmpty)
        #expect(probe.clicks == 0)
        #expect(probe.texts().isEmpty)
    }

    @Test("Escape takes the label back, and the press let go on a place drops nothing")
    func escape() {
        let probe = DragProbe()
        defer { probe.close() }
        probe.press([Self.row, CGPoint(x: 20, y: 30), CGPoint(x: 20, y: 45)], holding: true)
        #expect(probe.texts() == ["Notes"])
        probe.escape()
        #expect(probe.texts().isEmpty)
        probe.letGo(at: CGPoint(x: 20, y: 45))
        #expect(probe.drops.isEmpty)
    }
}
