//
//  Spinner.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI

// A spinning progress indicator on white, marked as animating if `marked`.
struct Spinner: View {
    // MARK: - Property
    let marked: Bool

    // MARK: - Public
    var body: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .animating(marked)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white)
    }
}
