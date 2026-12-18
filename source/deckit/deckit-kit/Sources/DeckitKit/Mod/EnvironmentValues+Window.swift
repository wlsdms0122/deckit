//
//  EnvironmentValues+Window.swift
//  DeckitKit
//
//  Created by JSilver on 12/19/26.
//

import SwiftUI

extension EnvironmentValues {
    // MARK: - Property
    // The id of the window whose surface a view is drawn in, nil outside a surface.
    @Entry var surfaceWindow: Int? = nil
}
