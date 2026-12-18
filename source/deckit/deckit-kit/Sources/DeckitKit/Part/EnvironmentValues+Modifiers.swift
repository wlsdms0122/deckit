//
//  EnvironmentValues+Modifiers.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension EnvironmentValues {
    // MARK: - Property
    // The modifier keys held in the surface a view is drawn in, nil outside a surface.
    @Entry var surfaceModifiers: SurfaceModifiers? = nil
}
