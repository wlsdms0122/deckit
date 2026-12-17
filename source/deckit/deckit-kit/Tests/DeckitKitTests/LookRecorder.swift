//
//  LookRecorder.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/17/26.
//

import SwiftUI
@testable import DeckitKit

// A view that tells `seen` the look in its environment each time it is drawn.
struct LookRecorder: View {
    // MARK: - Property
    @Environment(\.shellLook) private var look
    let seen: (ShellLook) -> Void

    var body: some View {
        let _ = seen(look)
        Color.clear.frame(width: 10, height: 10)
    }
}
