//
//  HeldMachine.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb
import DeckitShell

// The machine as Deckit.app gives it while it asks nothing of the person: it reads and writes no clipboard, shows no
// notification, opens nothing, holds no chord, chooses no folder and reveals no path, holds each ask to sit as a box
// until it is answered (`answer`) or the ask is cancelled, and floats each overlay window in a window off every screen,
// never shown. What the web engine keeps is kept in a file of the data folder.
@MainActor
final class HeldMachine: MachineClipboard, MachineNotifications, MachineOpening, MachineApp, MachineSitting,
    WebKeeping, MachineFolders, MachineReveal, MachineScreen, MachineFloating, MachineKeys {
    // MARK: - Property
    let app: (name: String, version: String)
    let engines: [Engine] = []
    let areas = [Rect(x: 0, y: 0, width: 1280, height: 800)]
    var pointerArea: Rect { areas[0] }
    let dark = false
    let inFront = false
    let reducedMotion = false
    // The boxes held, in the order they were raised.
    private(set) var boxes: [HeldBox] = []

    private let keptFile: URL
    private var kept: [String: JSONValue]
    private var floating: [Int: (window: HostWindow, stage: Stage)] = [:]
    private var answering: [UUID: CheckedContinuation<Int, Never>] = [:]

    // MARK: - Initializer
    init(app: (name: String, version: String), data: URL) {
        self.app = app
        keptFile = data.appending(path: "web.json")
        kept = (try? JSONDecoder().decode([String: JSONValue].self, from: Data(contentsOf: keptFile))) ?? [:]
    }

    // MARK: - Public
    func readText() -> String { "" }

    func writeText(_ text: String) {}

    func show(_ notification: MachineNotification, pressed: @escaping @MainActor () -> Void) async throws -> Bool {
        false
    }

    func open(web address: String, activates: Bool) async throws {}

    func open(file path: String, activates: Bool) async throws {}

    func app(for address: String) -> String { "" }

    func open(app address: String) async throws {}

    func restart() {}

    // Allow answers yes, and Deny, or the box put away, no.
    func ask(toSit user: User) async throws -> Bool {
        let box = HeldBox(message: "\(user.name) asks to sit", buttons: ["Deny", "Allow"], cancel: 0)
        let button = await hold(box)

        return box.buttons[button] == "Allow" && !Task.isCancelled
    }

    // The held box whose message is `message` answered with its button `button`, where it has one.
    func answer(_ message: String, with button: String) {
        guard let box = boxes.first(where: { $0.message == message }),
            let index = box.buttons.firstIndex(of: button)
        else { return }
        answered(box.id, with: index)
    }

    func read(_ key: String) -> JSONValue? {
        kept[key]
    }

    func write(_ key: String, _ value: JSONValue) {
        kept[key] = value
        if let data = try? JSONEncoder().encode(kept) { try? data.write(to: keptFile, options: .atomic) }
    }

    func chooseFolders(title: String, button: String, message: String, multiple: Bool) async -> [String] { [] }

    func reveal(_ path: String) {}

    func appearance(_ changed: @escaping @MainActor () -> Void) {}

    func float(_ id: Int, at frame: Rect) -> any DesktopStage {
        let window = HostWindow(
            kind: .floating,
            size: CGSize(width: frame.width, height: frame.height),
            title: "",
            activates: false
        )
        window.hide()
        let stage = Stage()
        stage.place(in: window)
        floating[id] = (window, stage)
        place(id, at: frame)

        return stage
    }

    func place(_ id: Int, at frame: Rect) {
        guard let window = floating[id]?.window else { return }
        window.setContentSize(CGSize(width: frame.width, height: frame.height))
        window.frame = CGRect(origin: CGPoint(x: -40000 + frame.x, y: -38000 + frame.y), size: window.frame.size)
    }

    func focus(_ id: Int) {}

    func sink(_ id: Int) {
        guard let held = floating.removeValue(forKey: id) else { return }
        held.stage.close()
        held.window.close()
    }

    func hold(_ keystroke: Chord.Keystroke, pressed: @escaping @MainActor () -> Void) -> (@MainActor () -> Void)? {
        nil
    }

    // MARK: - Private
    // The index of the button `box` is answered with, the box held until then.
    private func hold(_ box: HeldBox) async -> Int {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                boxes.append(box)
                answering[box.id] = continuation
            }
        } onCancel: {
            Task { @MainActor in self.answered(box.id, with: box.cancel) }
        }
    }

    private func answered(_ id: UUID, with button: Int) {
        guard let continuation = answering.removeValue(forKey: id) else { return }
        boxes.removeAll { $0.id == id }
        continuation.resume(returning: button)
    }
}
