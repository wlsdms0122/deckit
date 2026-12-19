//
//  DeckitKeyRecorder.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A key cell, as Settings' keyboard card draws one: it shows `keystroke`, and a press records the next key pressed in
// the mod's windows through `ShellKeys.record`, a modifier alone passed over. That key stops the recording and is told
// to `recorded`, nil for Backspace or Delete alone, which clears; Escape alone stops it untold, as does a second press
// or the next recording. It is read as a `button` named by `label`, `pressed` while it records, with the key's words
// as its value.
public struct DeckitKeyRecorder: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @State private var recording: Off?
    private let label: String
    private let keystroke: Keystroke?
    private let record: (@escaping (Keystroke) -> Void, @escaping () -> Void) throws -> Off
    private let recorded: (Keystroke?) -> Void

    public var body: some View {
        let token = look.token
        let isRecording = recording != nil
        Button {
            isRecording ? stop() : start()
        } label: {
            Text(isRecording ? "Type a key" : keystroke.map(Self.words) ?? "None")
                .font(DeckitToken.body.font)
                .foregroundStyle(isRecording || keystroke == nil ? token.muted.color : token.text.color)
                .padding(.horizontal, 8)
                .frame(minWidth: 64, minHeight: 22)
                .background(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .strokeBorder(isRecording ? token.focus.color : token.fill.color)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .read(
            role: "button",
            name: label,
            states: [isRecording ? "pressed" : "not pressed"],
            value: keystroke.map(Self.words) ?? ""
        )
        .onDisappear { stop() }
    }

    // MARK: - Initializer
    public init(_ label: String, keystroke: Keystroke?, keys: ShellKeys, recorded: @escaping (Keystroke?) -> Void) {
        self.init(label, keystroke: keystroke, record: { try keys.record($0, ended: $1) }, recorded: recorded)
    }

    init(
        _ label: String,
        keystroke: Keystroke?,
        record: @escaping (@escaping (Keystroke) -> Void, @escaping () -> Void) throws -> Off,
        recorded: @escaping (Keystroke?) -> Void
    ) {
        self.label = label
        self.keystroke = keystroke
        self.record = record
        self.recorded = recorded
    }

    // MARK: - Public
    // `keystroke` as its symbols and key: `⌃⌥⇧⌘K`.
    public static func words(_ keystroke: Keystroke) -> String {
        let marks = (keystroke.control ? "⌃" : "") + (keystroke.alt ? "⌥" : "") + (keystroke.shift ? "⇧" : "")
            + (keystroke.meta ? "⌘" : "")
        let key = ["Key", "Digit"].reduce(keystroke.code) { code, prefix in
            code.hasPrefix(prefix) ? String(code.dropFirst(prefix.count)) : code
        }
        return marks + key
    }

    // MARK: - Private
    private func start() {
        stop()
        let heard: (Keystroke) -> Void = { keystroke in
            guard !Self.isModifier(keystroke.code) else { return }
            stop()
            let isBare = !keystroke.control && !keystroke.alt && !keystroke.shift && !keystroke.meta
            if isBare && keystroke.code == "Escape" { return }
            recorded(isBare && ["Backspace", "Delete"].contains(keystroke.code) ? nil : keystroke)
        }
        recording = try? record(heard) { recording = nil }
    }

    // Whether `code` is a modifier's own key, or none.
    private static func isModifier(_ code: String) -> Bool {
        let sides = ["Meta", "Control", "Alt", "Shift"].flatMap { [$0 + "Left", $0 + "Right"] }
        return code.isEmpty || sides.contains(code) || ["CapsLock", "Fn", "OS"].contains { code.hasPrefix($0) }
    }

    private func stop() {
        recording?()
        recording = nil
    }
}
