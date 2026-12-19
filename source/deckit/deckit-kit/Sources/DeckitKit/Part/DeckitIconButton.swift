//
//  DeckitIconButton.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A button showing an icon, as `ui.iconButton` draws one: the symbol `symbol` in a square `size` tall, read as a
// `button` named by its `title`. `muted` rests it a step back until the pointer comes.
public struct DeckitIconButton: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @State private var isHovered = false
    private let symbol: String
    private let title: String
    private let size: ButtonSize
    private let muted: Bool
    private let action: () -> Void

    public var body: some View {
        let token = look.token
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size.height / 2))
                .frame(width: size.height, height: size.height)
                .foregroundStyle(muted && !isHovered ? token.muted.color : token.text.color)
                .background(
                    RoundedRectangle(cornerRadius: DeckitToken.controlRadius)
                        .fill(isHovered ? token.hover.color : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(title)
        .read(role: "button", name: title)
    }

    // MARK: - Initializer
    public init(
        symbol: String,
        title: String,
        size: ButtonSize = .medium,
        muted: Bool = false,
        action: @escaping () -> Void
    ) {
        self.symbol = symbol
        self.title = title
        self.size = size
        self.muted = muted
        self.action = action
    }
}
