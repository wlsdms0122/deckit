//
//  EnvironmentValues+Look.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

extension EnvironmentValues {
    // MARK: - Property
    // The look the shell told last, read by the kit's parts for their token.
    @Entry public var shellLook: ShellLook = .fallback
}
