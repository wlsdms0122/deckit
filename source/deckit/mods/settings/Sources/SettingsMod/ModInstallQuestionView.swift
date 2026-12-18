//
//  ModInstallQuestionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import DeckitKit

// What is asked before mods install, as the web's install dialog: its title, what they replace, each mod's
// dependencies and permissions headed by its name, the note on what a mod reaches, and the answers.
struct ModInstallQuestionView: View {
    // MARK: - Property
    let question: ModInstallQuestion
    // The mods listed, which name a dependency by its id.
    let mods: [ModRow]
    // Heard with `true` where the person agrees.
    let answered: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DeckitText(question.title)
                .font(.headline)
            if !question.message.isEmpty {
                DeckitText(question.message)
            }
            ForEach(question.asking) { plan in
                request(plan)
            }
            if question.hasNote {
                DeckitText(ModInstall.note)
                    .opacity(0.7)
            }
            HStack(spacing: 8) {
                Spacer()
                DeckitButton("Cancel") { answered(false) }
                DeckitButton(question.confirm) { answered(true) }
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    // MARK: - Private
    private func request(_ plan: ModInstallPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !plan.dependencies.isEmpty {
                DeckitSection("\(plan.nameAndVersion) depends on:") {
                    ForEach(plan.dependencies) { dependency in
                        HStack(spacing: 8) {
                            DeckitText(name(of: dependency.id))
                                .fontWeight(.semibold)
                            DeckitText(dependency.requirement)
                                .opacity(0.7)
                            Spacer(minLength: 8)
                            DeckitText(dependency.state)
                                .foregroundStyle(dependency.isSatisfied ? Color.secondary : Color.red)
                        }
                    }
                }
            }
            if !plan.permissions.isEmpty || plan.isBackground {
                DeckitSection("\(plan.nameAndVersion) asks for:") {
                    ForEach(plan.permissions) { permission in
                        DeckitText(permission.name)
                    }
                    if plan.isBackground {
                        DeckitText("Running in the background")
                    }
                }
            }
        }
    }

    private func name(of id: String) -> String {
        mods.first { mod in mod.id == id }?.name ?? id
    }
}
