//
//  EnvironmentValues+Read.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

extension EnvironmentValues {
    // MARK: - Property
    // The number of the marked part a view is held in, nil for none.
    @Entry var readParent: Int? = nil
    // Whether the pressable part a view marks holds its window's focus.
    @Entry var readFocused = false
    // Where the scrollers a view is held in show their content, in the surface's points, nil for none.
    @Entry var readClip: CGRect? = nil
}
