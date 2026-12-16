//
//  Screens.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitShell

// The machine's displays, from the top left of the main display, and the app's appearance.
@MainActor
final class Screens: MachineScreen {
    // MARK: - Property
    var areas: [Rect] {
        let height = Self.mainHeight
        return NSScreen.screens.map { Self.area(of: $0.visibleFrame, mainHeight: height) }
    }
    var pointerArea: Rect {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.screens.first
        guard let screen else { return Rect(x: 0, y: 0, width: 0, height: 0) }

        return Self.area(of: screen.visibleFrame, mainHeight: Self.mainHeight)
    }
    var dark: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
    var inFront: Bool {
        NSApp.isActive
    }
    var reducedMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private static var mainHeight: Double {
        NSScreen.screens.first.map { Double($0.frame.height) } ?? 0
    }

    private var observations: [NSKeyValueObservation] = []

    // MARK: - Public
    // `frame`, from the bottom left of the main display `mainHeight` high, from its top left.
    nonisolated static func area(of frame: CGRect, mainHeight: Double) -> Rect {
        Rect(
            x: Double(frame.minX),
            y: mainHeight - Double(frame.maxY),
            width: Double(frame.width),
            height: Double(frame.height)
        )
    }

    func appearance(_ changed: @escaping @MainActor () -> Void) {
        observations.append(NSApp.observe(\.effectiveAppearance) { _, _ in
            Task { @MainActor in changed() }
        })
    }
}
