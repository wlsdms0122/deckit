//
//  ProbeInput.swift
//  SurfaceProbeMod
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// What the probe's controls took: the presses of its button and the text typed into its field, told to `onChange` as
// `clicks <n>, text <text>` at each change, and an item chosen from its menu, told as `menu <item>`.
@MainActor
final class ProbeInput: ObservableObject {
    // MARK: - Property
    @Published var clicks = 0 {
        didSet { onChange?(summary) }
    }

    @Published var text = "" {
        didSet { onChange?(summary) }
    }

    var onChange: ((String) -> Void)?

    var summary: String { "clicks \(clicks), text \(text)" }

    // MARK: - Initializer
    // MARK: - Public
    func choose(_ item: String) {
        onChange?("menu \(item)")
    }

    // MARK: - Private
}
