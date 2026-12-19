//
//  StatusBarDeclared.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

// What a mod declares of its item: its name, the glyph it shows or none, and the id of its command or none.
struct StatusBarDeclared: Equatable {
    // MARK: - Property
    let name: String
    let icon: String?
    let command: String?
}
