//
//  DeckitToast.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A toast's card, as `ui.toast` draws one: `text`, read as a `status` where `done` and as an `alert` where a
// `failure`, which holds a `Close` button that runs `close` and, with `action`, one under the text that closes it
// and runs it.
public struct DeckitToast: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    private let text: String
    private let kind: ToastKind
    private let action: PartAction?
    private let close: () -> Void

    public var body: some View {
        let token = look.token
        let failure = kind == .failure
        VStack(alignment: .trailing, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                DeckitText(text)
                if failure {
                    Button(action: close) {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.plain)
                    .help("Close")
                    .read(role: "button", name: "Close")
                }
            }
            if failure, let action {
                DeckitButton(action.label, size: .small) {
                    close()
                    action.run()
                }
            }
        }
        .font(DeckitToken.body.font)
        .foregroundStyle(token.text.color)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.background.color))
        .read(role: failure ? "alert" : "status", name: "")
    }

    // MARK: - Initializer
    public init(_ text: String, kind: ToastKind = .done, action: PartAction? = nil, close: @escaping () -> Void) {
        self.text = text
        self.kind = kind
        self.action = action
        self.close = close
    }
}
