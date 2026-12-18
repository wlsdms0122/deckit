//
//  PlaygroundDetail.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The part picked: its name, a line of what it is, its kit type and the part live in each kind, size and state.
struct PlaygroundDetail: View {
    // MARK: - Property
    let part: PlaygroundPart
    let keys: ShellKeys?
    let files: ShellFiles?
    let page: PlaygroundPage?
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(part.name)
                    .font(.system(size: 20, weight: .semibold))
                    .read(role: "heading", name: part.name)
                Text(part.line)
                    .foregroundStyle(look.token.muted.color)
                Text(part.kitType)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(look.token.muted.color)
            }
            demo
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Private
    @ViewBuilder
    private var demo: some View {
        switch part.group {
        case .basics: PlaygroundBasicsDemo(id: part.id)
        case .input: PlaygroundInputDemo(id: part.id)
        case .form: PlaygroundFormDemo(id: part.id, keys: keys, files: files)
        case .lists: PlaygroundListsDemo(id: part.id)
        case .overlays: PlaygroundOverlaysDemo(id: part.id)
        case .dragAndDrop: PlaygroundDragDemo(id: part.id)
        case .motion: PlaygroundMotionDemo(id: part.id)
        case .tokens: PlaygroundTokensDemo(id: part.id)
        case .web: PlaygroundWebDemo(id: part.id, page: page)
        case .browser: PlaygroundBrowserDemo(id: part.id)
        }
    }
}
