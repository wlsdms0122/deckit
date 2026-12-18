//
//  ModDetailsView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A mod's row opened, as the web's details: a part for each it has, its title over it, what the mod contributes, the
// permissions it asks for, each with why, and where its files are.
struct ModDetailsView: View {
    // MARK: - Property
    let details: ModDetails

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !details.contributes.isEmpty {
                part("Contributes") {
                    DeckitText(Self.sentence(details.contributes.joined(separator: ", ")))
                }
            }
            if !details.permissions.isEmpty {
                part("Permissions") {
                    ForEach(details.permissions) { permission in
                        permissionLine(permission)
                    }
                }
            }
            if !details.location.isEmpty {
                part("Location") {
                    DeckitSelectableText(details.location)
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Private
    private static func sentence(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }

    private func part(_ title: String, @ViewBuilder body: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            DeckitText(title)
                .opacity(0.6)
            body()
        }
    }

    private func permissionLine(_ permission: ModPermission) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if !permission.name.isEmpty {
                    DeckitText(permission.name)
                }
                DeckitText(permission.id)
                    .opacity(0.6)
            }
            DeckitText(permission.reason)
                .opacity(0.7)
            if !permission.isUsable {
                DeckitText(ModPermission.unusable)
                    .foregroundStyle(.red)
            }
        }
    }
}
