//
//  ActivitySectionView.swift
//  SettingsMod
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI
import DeckitKit

// The Activity section, as the web's: every mod running now, an app or not, its run's state where it starts or stops,
// how long it has run and what is wrong with it, with a quit and a restart; and the mods that ask to run in the
// background, each with its reason.
struct ActivitySectionView: View {
    // MARK: - Property
    // How often the time a mod has run for is drawn again.
    private static let tick: TimeInterval = 30

    @ObservedObject var board: SettingsBoard
    @Environment(\.shellLook) private var look

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DeckitText(
                "The mods running now, apps or not, and for how long. Quit one, or restart it. Below, the mods that "
                    + "run in the background, which start with the app, and why each asks to."
            )
            .opacity(0.7)
            .padding(.horizontal, 4)
            DeckitSection("Running") {
                if board.runs.isEmpty {
                    none("No mod is running.")
                }
                TimelineView(.periodic(from: .now, by: Self.tick)) { timeline in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(board.runs) { run in
                            runRow(run, at: timeline.date)
                        }
                    }
                }
            }
            DeckitSection("In the background") {
                if board.backgrounds.isEmpty {
                    none("No mod asks to run in the background.")
                }
                ForEach(board.backgrounds) { mod in
                    VStack(alignment: .leading, spacing: 1) {
                        DeckitText(mod.name)
                        DeckitText(mod.reason)
                            .foregroundStyle(look.token.muted.color)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Private
    private func none(_ words: String) -> some View {
        DeckitText(words)
            .foregroundStyle(look.token.muted.color)
            .padding(.horizontal, 8)
    }

    private func runRow(_ run: ActivityRun, at now: Date) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    DeckitText(run.name)
                        .lineLimit(1)
                    if !run.stateText.isEmpty {
                        DeckitChip(run.stateText)
                    }
                }
                let line = run.line(at: now)
                if !line.isEmpty {
                    DeckitText(line)
                        .foregroundStyle(look.token.muted.color)
                }
                if !run.problems.isEmpty {
                    DeckitSelectableText(run.problems.joined(separator: "\n"))
                        .foregroundStyle(look.token.alertInk.color)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if run.ownsInterface {
                DeckitIconButton(symbol: "link", title: "Show the interfaces it owns", size: .small, muted: true) {
                    board.current = SettingsSection.interfaces.rawValue
                }
            }
            if run.canRestart {
                DeckitIconButton(symbol: "arrow.clockwise", title: "Restart this mod", size: .small, muted: true) {
                    board.onRelaunch(run)
                }
            }
            if run.canQuit {
                DeckitIconButton(symbol: "power", title: "Quit this mod", size: .small, muted: true) {
                    board.onQuit(run)
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}
