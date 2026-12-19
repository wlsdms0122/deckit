//
//  DeckitToggle.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// A switch, as `ui.toggle` draws one: a press flips `isOn`. It is read as a `switch` named by `label`, `checked` or
// `unchecked`, and `disabled` where `isEnabled` is false.
public struct DeckitToggle: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    @Binding private var isOn: Bool
    private let label: String
    private let isEnabled: Bool

    public var body: some View {
        let token = look.token
        Button {
            isOn.toggle()
        } label: {
            Capsule()
                .fill(isOn ? token.focus.color : token.fill.color)
                .frame(width: 30, height: 16)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(Color.white)
                        .padding(2)
                }
                .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .animation(DeckitToken.press.animation, value: isOn)
        .read(role: "switch", name: label, states: (isEnabled ? [] : ["disabled"]) + [isOn ? "checked" : "unchecked"])
    }

    // MARK: - Initializer
    public init(isOn: Binding<Bool>, label: String, isEnabled: Bool = true) {
        _isOn = isOn
        self.label = label
        self.isEnabled = isEnabled
    }
}
