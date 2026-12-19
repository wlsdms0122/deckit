//
//  PlaygroundFormDemo.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The form parts live: the toggle, the select, the segmented control, the stepper, the key cell, the chip, the section
// and selectable text.
struct PlaygroundFormDemo: View {
    // MARK: - Property
    private static let sizes = [
        PartChoice("small", label: "Small"),
        PartChoice("medium", label: "Medium"),
        PartChoice("large", label: "Large")
    ]
    private static let sections = [
        ContentsSection(id: "general", title: "General", glyph: "gear"),
        ContentsSection(id: "keyboard", title: "Keyboard", glyph: "keyboard"),
        ContentsSection(id: "mods", title: "Mods", glyph: "puzzle"),
        ContentsSection(id: "about", title: "About", glyph: "info")
    ]

    let id: String
    let keys: ShellKeys?
    let files: ShellFiles?
    @State private var isShown = true
    @State private var size = "medium"
    @State private var width = "small"
    @State private var textSize = 13.0
    @State private var keystroke: Keystroke? = Keystroke(code: "KeyK", meta: true)
    @State private var chips = ["Beta", "Native"]
    @State private var contentsSection = "general"
    @State private var isTargeted = false
    @State private var dropped: [String] = []
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch id {
            case "toggle": toggle
            case "select": select
            case "segmented": segmented
            case "stepper": stepper
            case "key-recorder": keyRecorder
            case "chip": chip
            case "section": section
            case "selectable-text": selectableText
            case "contents": contents
            case "files-drop": filesDrop
            default: EmptyView()
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private var toggle: some View {
        PlaygroundBox("On and off") {
            HStack {
                DeckitToggle(isOn: $isShown, label: "Show hidden files")
                Text(isShown ? "On" : "Off")
                    .foregroundStyle(look.token.muted.color)
            }
        }
        PlaygroundBox("Disabled") {
            DeckitToggle(isOn: .constant(false), label: "Sync", isEnabled: false)
        }
    }

    private var select: some View {
        PlaygroundBox("Three choices") {
            DeckitSelect(selection: $size, label: "Size", choices: Self.sizes)
        }
    }

    private var segmented: some View {
        PlaygroundBox("Three choices") {
            DeckitSegmented(selection: $width, label: "Width", choices: Self.sizes)
        }
    }

    private var stepper: some View {
        PlaygroundBox("From 9 to 24 points") {
            DeckitStepper(value: $textSize, label: "Text size", range: 9...24, unit: " pt")
        }
    }

    @ViewBuilder
    private var keyRecorder: some View {
        PlaygroundBox("Press it, then a key") {
            if let keys {
                DeckitKeyRecorder("Open Playground", keystroke: keystroke, keys: keys) { keystroke = $0 }
            } else {
                Text("No shell to record through")
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }

    @ViewBuilder
    private var chip: some View {
        PlaygroundBox("Removable") {
            HStack {
                ForEach(chips, id: \.self) { words in
                    DeckitChip(words) { chips.removeAll { $0 == words } }
                }
            }
        }
        PlaygroundBox("Plain") {
            DeckitChip("Read only")
        }
    }

    private var section: some View {
        DeckitSection("General") {
            HStack {
                Text("Show hidden files")
                Spacer()
                DeckitToggle(isOn: $isShown, label: "Show hidden files")
            }
        }
    }

    private var selectableText: some View {
        PlaygroundBox("Select and copy") {
            DeckitSelectableText("Deckit 1.0 (build 42)")
        }
    }

    private var contents: some View {
        DeckitContents(sections: PlaygroundFormDemo.sections, current: $contentsSection) { section in
            DeckitSection(section.title) {
                Text("The \(section.title) settings.")
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
            }
        }
        .frame(height: 260)
    }

    @ViewBuilder
    private var filesDrop: some View {
        PlaygroundBox("Drop files from outside the app") {
            if let files {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dropped.isEmpty ? "Drop to show their paths" : "\(dropped.count) dropped")
                        .foregroundStyle(isTargeted ? look.token.text.color : look.token.muted.color)
                    ForEach(dropped, id: \.self) { path in
                        Text(path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(isTargeted ? look.token.text.color : look.token.muted.color)
                )
                .filesDrop(files, targeted: { isTargeted = $0 }, dropped: { dropped = $0 })
                .read(role: "group", name: "Drop target")
            } else {
                Text("No shell to ask the dropped files of")
                    .foregroundStyle(look.token.muted.color)
            }
        }
    }
}
