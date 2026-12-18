//
//  QuickPickScope.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

// The chip before a quick pick's field, naming what it picks among: `label`, after `icon` where it has one, an app
// icon or, where `isAppIcon` is false, a kit icon.
public struct QuickPickScope: Equatable, Sendable {
    // MARK: - Property
    public let icon: String?
    public let label: String
    public let isAppIcon: Bool

    // MARK: - Initializer
    public init(_ label: String, icon: String? = nil, isAppIcon: Bool = true) {
        self.label = label
        self.icon = icon
        self.isAppIcon = isAppIcon
    }
}
