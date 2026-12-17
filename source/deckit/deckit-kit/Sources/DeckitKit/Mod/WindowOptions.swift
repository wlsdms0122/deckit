//
//  WindowOptions.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import Foundation

// A window to open: `name` one per run, opening the one open orders it front; `level` 'normal', 'overlay' or 'panel';
// its size in points where given, its title, and what it shows. A panel window stands under `anchor`, or at `place`,
// one of the places the shell names ('top-right', 'top-left'), or in the bar with neither. `activates` false puts it
// in front with the keyboard left where it is. `titleBar` is the bar's look the app names, where given.
public struct WindowOptions {
    // MARK: - Property
    public let name: String
    public let level: String
    public let width: Double?
    public let height: Double?
    public let title: String?
    public let anchor: WindowAnchor?
    public let place: String?
    public let activates: Bool
    public let titleBar: String?
    public let content: WindowContent

    // MARK: - Initializer
    public init(
        name: String,
        level: String = "normal",
        width: Double? = nil,
        height: Double? = nil,
        title: String? = nil,
        anchor: WindowAnchor? = nil,
        place: String? = nil,
        activates: Bool = true,
        titleBar: String? = nil,
        content: WindowContent
    ) {
        self.name = name
        self.level = level
        self.width = width
        self.height = height
        self.title = title
        self.anchor = anchor
        self.place = place
        self.activates = activates
        self.titleBar = titleBar
        self.content = content
    }
}
