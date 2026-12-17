//
//  DragProbe.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import AppKit
import Deck
import SwiftUI
@testable import DeckitKit

// A drag area hosted in a window away from every screen: a row that carries `Notes` (y 0 to 30, clicks counted),
// a zone that lands it (30 to 60), one it stays in (60 to 80) and nothing (80 to 100). Points are from the top left.
@MainActor
final class DragProbe {
    // MARK: - Property
    private(set) var clicks = 0
    private(set) var drops: [String] = []
    private var surface: HostedSurface?

    // MARK: - Initializer
    init() {
        let root = VStack(spacing: 0) {
            Color.clear
                .frame(height: 30)
                .contentShape(Rectangle())
                .press { [unowned self] in clicks += 1 }
                .dragSource(DragCarried(kind: "window", payload: .string("w1"), text: "Notes"))
            Color.clear
                .frame(height: 30)
                .dropTarget(kind: "window") { _, _ in
                    DropPlace(mark: "work")
                } onDrop: { [unowned self] payload, place in
                    drop(payload, place)
                }
            Color.clear
                .frame(height: 20)
                .dropTarget(kind: "window") { _, _ in
                    DropPlace(mark: "home", stays: true)
                } onDrop: { [unowned self] payload, place in
                    drop(payload, place)
                }
            Spacer()
        }
        .dragArea()
        let surface = HostedSurface(root)
        surface.window.orderFrontRegardless()
        surface.window.makeKey()
        surface.hosting.layoutSubtreeIfNeeded()
        self.surface = surface
    }

    // MARK: - Public
    // A press at the first point, moved through the rest, let go at the last unless `holding`.
    func press(_ points: [CGPoint], holding: Bool = false) {
        guard let first = points.first, let last = points.last else { return }
        send(.leftMouseDown, at: first)
        for point in points.dropFirst() { send(.leftMouseDragged, at: point) }
        if !holding { send(.leftMouseUp, at: last) }
    }

    func letGo(at point: CGPoint) {
        send(.leftMouseUp, at: point)
    }

    func escape() {
        guard let window = surface?.window, let key = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "\u{1B}",
            charactersIgnoringModifiers: "\u{1B}",
            isARepeat: false,
            keyCode: 53
        ) else { return }
        window.sendEvent(key)
        settle()
    }

    // The text lines the area reads, the label's among them while a thing is carried.
    func texts() -> [String] {
        guard case let .object(outline)? = surface?.reading.answer("outline({})"),
              case let .array(lines)? = outline["lines"]
        else { return [] }
        return lines.compactMap { line in
            guard case let .object(members) = line,
                  members["role"] == .string("text"),
                  case let .string(name)? = members["name"]
            else { return nil }
            return name
        }
    }

    func close() {
        surface?.window.close()
        surface = nil
    }

    // MARK: - Private
    private func drop(_ payload: JSONValue, _ place: DropPlace) {
        guard case let .string(text) = payload else { return }
        drops.append("\(text) \(place.mark)")
    }

    private func send(_ type: NSEvent.EventType, at point: CGPoint) {
        guard let window = surface?.window, let hosting = surface?.hosting, let event = NSEvent.mouseEvent(
            with: type,
            location: CGPoint(x: point.x, y: hosting.bounds.height - point.y),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: type == .leftMouseUp ? 0 : 1
        ) else { return }
        window.sendEvent(event)
        settle()
    }

    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        surface?.hosting.layoutSubtreeIfNeeded()
    }
}
