//
//  PlaygroundGroup.swift
//  PlaygroundMod
//
//  Created by JSilver on 12/18/26.
//

// A role the parts are grouped by, in the order the list shows them, as the web side groups its parts.
enum PlaygroundGroup: String, CaseIterable, Sendable {
    case basics
    case input
    case form
    case lists
    case overlays
    case dragAndDrop
    case motion
    case tokens
    case web
    case browser

    // MARK: - Property
    var title: String {
        switch self {
        case .basics: "Basics"
        case .input: "Input"
        case .form: "Form"
        case .lists: "Lists"
        case .overlays: "Overlays"
        case .dragAndDrop: "Drag and drop"
        case .motion: "Motion"
        case .tokens: "Tokens"
        case .web: "Web"
        case .browser: "Browser"
        }
    }
}
