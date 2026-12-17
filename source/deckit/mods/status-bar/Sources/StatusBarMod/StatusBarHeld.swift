//
//  StatusBarHeld.swift
//  StatusBarMod
//
//  Created by JSilver on 12/18/26.
//

// What a mod's item holds once it set it: what it declared, or gave in its set, and what it set.
struct StatusBarHeld: Equatable {
    // MARK: - Property
    let declared: StatusBarDeclared
    let label: String
    let count: Int?
    let tone: StatusBarTone
}
