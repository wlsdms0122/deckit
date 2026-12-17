//
//  QuickPickScope.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

// The chip before a quick pick's field, naming what it picks among: `label`, after the app icon `icon` where it has
// one.
public struct QuickPickScope: Equatable, Sendable {
    // MARK: - Property
    public let icon: String?
    public let label: String

    // MARK: - Initializer
    public init(_ label: String, icon: String? = nil) {
        self.label = label
        self.icon = icon
    }
}
