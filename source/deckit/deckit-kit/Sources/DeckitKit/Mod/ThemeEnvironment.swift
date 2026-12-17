//
//  ThemeEnvironment.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// The current look of `theme` in a view's environment, and the colour scheme it is drawn in.
struct ThemeEnvironment: ViewModifier {
    // MARK: - Property
    @ObservedObject var theme: ShellTheme

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(\.shellLook, theme.look)
            .environment(\.colorScheme, theme.look.dark ? .dark : .light)
    }
}
