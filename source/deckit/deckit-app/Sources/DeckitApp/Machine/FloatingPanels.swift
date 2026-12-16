//
//  FloatingPanels.swift
//  DeckitApp
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import DeckitShell

// Each overlay window in a non-activating panel floating over every app's windows, on screen; the displays it
// floats over are `screen`'s.
@MainActor
final class FloatingPanels: MachineFloating, MachineScreen {
    // MARK: - Property
    var areas: [Rect] { screen.areas }
    var pointerArea: Rect { screen.pointerArea }
    var dark: Bool { screen.dark }
    var inFront: Bool { screen.inFront }
    var reducedMotion: Bool { screen.reducedMotion }

    private let screen: any MachineScreen
    private var floating: [Int: FloatingWindow] = [:]

    // MARK: - Initializer
    init(screen: any MachineScreen) {
        self.screen = screen
    }

    // MARK: - Public
    func appearance(_ changed: @escaping @MainActor () -> Void) {
        screen.appearance(changed)
    }

    func float(_ id: Int, at frame: Rect) -> any DesktopStage {
        let window = HostWindow(
            kind: .floating,
            size: CGSize(width: frame.width, height: frame.height),
            title: "",
            activates: true
        )
        let stage = Stage()
        stage.place(in: window)
        floating[id] = FloatingWindow(window: window, stage: stage)
        place(id, at: frame)
        window.window.orderFrontRegardless()

        return stage
    }

    func place(_ id: Int, at frame: Rect) {
        floating[id]?.window.frame = CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
    }

    func focus(_ id: Int) {
        floating[id]?.window.show()
    }

    func sink(_ id: Int) {
        guard let held = floating.removeValue(forKey: id) else { return }
        held.stage.close()
        held.window.close()
    }
}
