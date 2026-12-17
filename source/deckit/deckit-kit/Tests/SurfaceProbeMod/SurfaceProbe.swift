//
//  SurfaceProbe.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI
import DeckitKit

// The surface probe, a native mod the test ships with the app as its executable native/Mod: as it attaches it opens
// the window `main`, 400 by 300, that shows the two halves of `Halves` under its `Controls`, its `SeatRows` and its
// `Sweep`, and titles the window with what they took.
final class SurfaceProbe: NativeMod {
    // MARK: - Property
    private let input = ProbeInput()

    // MARK: - Initializer
    required init() {}

    // MARK: - Public
    override func attach(_ shell: ShellHandle, _ deckit: DeckitHandle, _ frameworks: Frameworks) async throws {
        let options = WindowOptions(
            name: "main",
            width: 400,
            height: 300,
            title: "Surface Probe",
            content: .view(AnyView(ZStack(alignment: .topLeading) {
                Halves()
                Controls(input: input)
                SeatRows()
                Sweep()
            }))
        )
        let window = try await shell.windows.open(options)
        input.onChange = { [weak window] title in try? window?.setTitle(title) }
    }

    // MARK: - Private
}
