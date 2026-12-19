//
//  ModSettingsSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The Mod Settings section, as the web's: a card per mod that declares a setting or sets buttons, a row per setting
// with its control by its kind and per button; a number left unset shows Default, and one set is set back by Default.
// What a row's change or button answers is said under it. The card `show-settings-of` goes to is scrolled to and
// marked for a moment, read as selected.
struct ModSettingsSectionView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        ScrollViewReader { proxy in
            cards
                .onChange(of: board.markedMod) { _, marked in
                    guard let marked else { return }
                    withAnimation { proxy.scrollTo(marked, anchor: .top) }
                }
        }
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(
                "Choices each mod offers. A mod declares them; what you choose is kept for it, so an update keeps it."
            )
            .opacity(0.7)
            .padding(.horizontal, 4)
            if !board.modSettingsMessage.isEmpty {
                DeckitText(board.modSettingsMessage)
                    .opacity(0.6)
                    .padding(.horizontal, 8)
            }
            ForEach(board.modSettings) { group in
                let isMarked = board.markedMod == group.id
                DeckitSection(group.name) {
                    ForEach(group.settings) { setting in
                        VStack(alignment: .leading, spacing: 0) {
                            SettingRowView(label: setting.kind == .button ? "" : setting.label, hint: setting.hint) {
                                control(setting, of: group)
                            }
                            if let answer = board.modSettingAnswers[ModSettingAnswer.key(group.id, setting.id)] {
                                DeckitText(answer.text)
                                    .foregroundStyle((answer.isFailed ? look.token.alertInk : look.token.muted).color)
                                    .padding(.bottom, 6)
                            }
                        }
                    }
                }
                .background(isMarked ? look.token.selected.color : .clear)
                .accessibilityAddTraits(isMarked ? .isSelected : [])
                .id(group.id)
            }
        }
    }

    // MARK: - Private
    @ViewBuilder
    private func control(_ setting: ModSetting, of group: ModSettingsGroup) -> some View {
        let set = { (value: Value) in board.onModSetting(group.id, setting.id, value) }
        switch setting.kind {
        case .toggle:
            DeckitToggle(
                isOn: Binding(get: { setting.value == .bool(true) }, set: { set(.bool($0)) }),
                label: setting.label
            )
        case .segmented:
            DeckitSegmented(selection: choice(setting, set), label: setting.label, choices: choices(setting))
        case .select:
            DeckitSelect(selection: choice(setting, set), label: setting.label, choices: choices(setting))
        case .stepper:
            HStack(spacing: 6) {
                if setting.isUnsettable && setting.value == .null {
                    DeckitButton("Default") { set(.number(setting.inherited)) }
                } else {
                    DeckitStepper(
                        value: Binding(get: { setting.value.number ?? setting.inherited }, set: { set(.number($0)) }),
                        label: setting.label,
                        range: range(setting),
                        step: setting.step,
                        unit: setting.unit
                    )
                    if setting.isUnsettable {
                        DeckitButton("Default") { set(.null) }
                    }
                }
            }
        case .field:
            DeckitField(
                text: Binding(get: { setting.value.string ?? "" }, set: { set(.string($0)) }),
                label: setting.label,
                glyph: { EmptyView() }
            )
            .frame(width: 220)
        case .button:
            DeckitButton(setting.label) { board.onModButton(group.id, setting) }
        }
    }

    private func range(_ setting: ModSetting) -> ClosedRange<Double> {
        (setting.minimum ?? -.greatestFiniteMagnitude)...(setting.maximum ?? .greatestFiniteMagnitude)
    }

    // A choice is told by its place among the setting's options.
    private func choices(_ setting: ModSetting) -> [PartChoice<Int>] {
        setting.options.enumerated().map { index, option in PartChoice(index, label: option.label) }
    }

    private func choice(_ setting: ModSetting, _ set: @escaping (Value) -> Void) -> Binding<Int> {
        Binding(
            get: { setting.options.firstIndex { option in option.value == setting.value } ?? -1 },
            set: { index in
                guard setting.options.indices.contains(index) else { return }
                set(setting.options[index].value)
            }
        )
    }
}
