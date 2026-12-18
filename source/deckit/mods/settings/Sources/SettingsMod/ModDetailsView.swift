//
//  ModDetailsView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// A mod's row opened, as the web's details: a part for each it has, its title over it, what the mod contributes, the
// interfaces it uses, a chip each, in which mod's window its view is shown, the permissions it asks for, each with
// why, where its files are and what it has where deck keeps it.
struct ModDetailsView: View {
    // MARK: - Property
    let details: ModDetails
    // What the mod has where deck keeps it; nil until it is read.
    let usage: ModUsage?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !details.contributes.isEmpty {
                part("Contributes") {
                    DeckitText(Self.sentence(details.contributes.joined(separator: ", ")))
                }
            }
            if !details.uses.isEmpty {
                part("Interfaces") {
                    HStack(spacing: 6) {
                        ForEach(details.uses) { use in
                            DeckitChip(use.text)
                                .opacity(use.isQuiet ? 0.6 : 1)
                                .help(use.why)
                        }
                    }
                }
            }
            if !details.view.isEmpty {
                part("View") {
                    DeckitText(details.view)
                }
            }
            if !details.permissions.isEmpty {
                part("Permissions") {
                    ForEach(details.permissions) { permission in
                        permissionLine(permission)
                    }
                }
            }
            part("Location") {
                if !details.location.isEmpty {
                    DeckitSelectableText(details.location)
                }
                if let usage {
                    DeckitText(usage.text)
                        .opacity(0.6)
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
