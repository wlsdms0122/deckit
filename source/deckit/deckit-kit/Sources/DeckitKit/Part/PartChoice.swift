//
//  PartChoice.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI

// One choice of a select or a segmented control: `value` told when it is chosen, `label` the words it shows.
public struct PartChoice<Choice: Hashable>: Hashable {
    // MARK: - Property
    public let value: Choice
    public let label: String

    // MARK: - Initializer
    public init(_ value: Choice, label: String) {
        self.value = value
        self.label = label
    }
}
