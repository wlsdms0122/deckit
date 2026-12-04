//
//  RecordingMachine.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/4/26.
//

import Foundation
@testable import DeckitShell

// The machine as a test stands it in: it keeps what it is asked, in `asked`, each a line, and touches nothing of the
// real machine. The test chooses the folders (`chosen`), sets the displays and the appearance, and presses a held key
// (`press`). Each window floating holds a recording stage (`floated`).
@MainActor
final class RecordingMachine: MachineFolders, MachineReveal, MachineKeys, MachineScreen, MachinePreview,
    MachineFloating {
    // MARK: - Property
    private(set) var asked: [String] = []
    var chosen: [String] = []
    var areas: [Rect] = [Rect(x: 0, y: 0, width: 1440, height: 900)]
    var pointerArea: Rect { areas[pointerOn] }
    var pointerOn = 0
    private(set) var dark = false
    let reducedMotion = false
    var inFront = true
    private(set) var floated: [Int: RecordingStage] = [:]

    private var held: [Chord.Keystroke: @MainActor () -> Void] = [:]
    private var changed: [@MainActor () -> Void] = []

    // MARK: - Initializer
    init() {}

    // MARK: - Lifecycle
    func chooseFolders(title: String, button: String, message: String, multiple: Bool) async -> [String] {
        asked.append("folders \(title) \(button) \(message) \(multiple)")
        return multiple ? chosen : Array(chosen.prefix(1))
    }

    func reveal(_ path: String) {
        asked.append("reveal \(path)")
    }

    func hold(_ keystroke: Chord.Keystroke, pressed: @escaping @MainActor () -> Void) -> (@MainActor () -> Void)? {
        guard held[keystroke] == nil else { return nil }
        asked.append("hold \(Self.line(keystroke))")
        held[keystroke] = pressed
        return { [weak self] in
            guard let self, held.removeValue(forKey: keystroke) != nil else { return }
            asked.append("let go \(Self.line(keystroke))")
        }
    }

    func appearance(_ changed: @escaping @MainActor () -> Void) {
        self.changed.append(changed)
    }

    func preview(file path: String, title: String) {
        asked.append("preview \(path) \(title)")
    }

    func closePreview() {
        asked.append("close preview")
    }

    func float(_ id: Int, at frame: Rect) -> any DesktopStage {
        asked.append("float \(id) \(Self.line(frame))")
        let stage = RecordingStage()
        stage.size = frame.size
        floated[id] = stage
        return stage
    }

    func place(_ id: Int, at frame: Rect) {
        asked.append("place \(id) \(Self.line(frame))")
        floated[id]?.resize(frame.size)
    }

    func focus(_ id: Int) {
        asked.append("focus \(id)")
    }

    func sink(_ id: Int) {
        asked.append("sink \(id)")
        floated[id] = nil
    }

    // MARK: - Public
    // The person presses `keystroke` anywhere on the machine: whoever holds it hears it.
    func press(_ keystroke: Chord.Keystroke) {
        held[keystroke]?()
    }

    // The appearance turns dark, or light.
    func turn(dark: Bool) {
        guard dark != self.dark else { return }
        self.dark = dark
        changed.forEach { $0() }
    }

    // MARK: - Private
    private static func line(_ frame: Rect) -> String {
        "\(Int(frame.x)),\(Int(frame.y)) \(Int(frame.width))x\(Int(frame.height))"
    }

    private static func line(_ keystroke: Chord.Keystroke) -> String {
        (Chord.Modifier.allCases.filter { keystroke.holds($0) }.map(\.rawValue) + [keystroke.code])
            .joined(separator: "+")
    }
}
