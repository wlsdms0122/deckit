//
//  SpacesOutline.swift
//  SpacesMod
//
//  Created by JSilver on 12/17/26.
//

import Foundation

// A window in a miniature: its id, its app's mod and where it stands, in the miniature's points.
struct SpacesOutline: Equatable, Identifiable {
    // MARK: - Property
    let id: Int
    let mod: String
    let frame: CGRect
}
