//
//  EnvironmentValues+Wheel.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension EnvironmentValues {
    // MARK: - Property
    // The parts of the surface a view is drawn in that take the wheel, nil outside a surface.
    @Entry var surfaceWheel: SurfaceWheel? = nil
}
