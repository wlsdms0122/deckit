//
//  GeneralSectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// The General section, as the web's: the face text is in and its size, which every mod's text follows where the mod
// chooses none.
struct GeneralSectionView: View {
    // MARK: - Property
    @ObservedObject var board: SettingsBoard

    var body: some View {
        let fonts = board.general
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(
                "The font and size of text in every mod, wherever a mod does not choose its own. "
                    + "A mod's own font settings follow these while they are Default."
            )
            .opacity(0.7)
            .padding(.horizontal, 4)
            DeckitSection("General") {
                SettingRowView(
                    label: "Font",
                    hint: "The face of notes, files and any text a mod leaves unstyled. Default is the app's own."
                ) {
                    DeckitSelect(
                        selection: Binding(
                            get: { fonts.chosen },
                            set: { board.onFonts(board.general.choosing(text: $0)) }
                        ),
                        label: "Font",
                        choices: fonts.choices
                    )
                }
                SettingRowView(label: "Text size", hint: "The size of that text.") {
                    DeckitStepper(
                        value: Binding(
                            get: { fonts.size },
                            set: { board.onFonts(board.general.choosing(size: $0)) }
                        ),
                        label: "Text size",
                        range: GeneralFonts.sizes,
                        unit: " px"
                    )
                }
            }
        }
    }
}
