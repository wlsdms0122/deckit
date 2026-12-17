//
//  WheelBoard.swift
//  DeckitKitTests
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
@testable import DeckitKit

// A part 200 by 100 that takes the wheel, and in it, 20 from its top left, a part 40 by 40 that takes it too.
struct WheelBoard: View {
    // MARK: - Property
    let probe: WheelProbe

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: 200, height: 100)
                .wheel { delta in probe.outer = delta }
            Color.clear
                .frame(width: 40, height: 40)
                .wheel { delta in probe.inner = delta }
                .padding(.leading, 20)
                .padding(.top, 20)
        }
        .frame(width: 200, height: 100, alignment: .topLeading)
    }
}
