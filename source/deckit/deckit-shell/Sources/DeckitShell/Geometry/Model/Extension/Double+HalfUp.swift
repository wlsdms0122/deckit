//
//  Double+HalfUp.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation

extension Double {
    // The nearest whole, a half rounded up, toward positive infinity.
    var halfUp: Double { (self + 0.5).rounded(.down) }
}
