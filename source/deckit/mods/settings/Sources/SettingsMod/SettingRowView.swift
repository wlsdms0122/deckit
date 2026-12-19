//
//  SettingRowView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A setting's row in a section's well: its label over its hint, its control at the end.
struct SettingRowView<Control: View>: View {
    // MARK: - Property
    private let label: String
    private let hint: String
    private let control: Control

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                DeckitText(label)
                DeckitText(hint)
                    .opacity(0.6)
            }
            Spacer(minLength: 8)
            control
        }
        .padding(.vertical, 6)
    }

    // MARK: - Initializer
    init(label: String, hint: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.hint = hint
        self.control = control()
    }
}
