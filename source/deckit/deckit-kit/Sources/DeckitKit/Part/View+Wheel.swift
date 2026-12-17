//
//  View+Wheel.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

extension View {
    // MARK: - Public
    // The view turned by the wheel where it is laid: `action` hears each turn over it, how far it goes, down and to
    // the right, as the web's wheel tells it. A turn goes to the smallest such view under it.
    public func wheel(_ action: @escaping (CGVector) -> Void) -> some View {
        modifier(WheelModifier(action: action))
    }
}
