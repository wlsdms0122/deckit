//
//  DeckitNotice.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// What went wrong, or what to look out for, where the result would be, as `ui.notice` draws it: a tinted well with
// `text`, the raw `details` behind a `Details` button read `expanded` while they show, and `action` under the text.
// A `failure` is read as an `alert`; a `warning` is not marked, its words read as text.
public struct DeckitNotice: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @State private var isOpen = false
    private let kind: NoticeKind
    private let text: String
    private let details: String
    private let action: PartAction?

    public var body: some View {
        switch kind {
        case .failure:
            well.read(role: "alert", name: "")
        case .warning:
            well
        }
    }

    // MARK: - Initializer
    public init(_ text: String, kind: NoticeKind = .failure, details: String = "", action: PartAction? = nil) {
        self.kind = kind
        self.text = text
        self.details = details
        self.action = action
    }

    // MARK: - Private
    private var well: some View {
        let token = look.token
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(token.muted.color)
            VStack(alignment: .leading, spacing: 6) {
                DeckitText(text)
                if !details.isEmpty {
                    Button {
                        isOpen.toggle()
                    } label: {
                        Label("Details", systemImage: isOpen ? "chevron.down" : "chevron.right")
                    }
                    .buttonStyle(.plain)
                    .read(role: "button", name: "Details", states: isOpen ? ["expanded"] : [])
                    if isOpen {
                        DeckitText(details).font(.system(size: 11, design: .monospaced))
                    }
                }
                if let action {
                    DeckitButton(action.label, size: .small, action: action.run)
                }
            }
            Spacer(minLength: 0)
        }
        .font(DeckitToken.body.font)
        .foregroundStyle(token.text.color)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: DeckitToken.controlRadius).fill(token.hover.color))
    }
}
