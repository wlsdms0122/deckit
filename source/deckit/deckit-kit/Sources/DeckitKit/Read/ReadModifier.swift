//
//  ReadModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import SwiftUI

// A view marked as a part a seat reads, with its role, name and state words: its number is kept as long as the view
// is, its frame is measured in the surface's coordinate space, and the parts its content marks are held in it.
struct ReadModifier: ViewModifier {
    // MARK: - Property
    private static var last = 0

    let role: String
    let name: String
    let states: [String]
    @State private var number = ReadModifier.next()
    @Environment(\.readParent) private var parent
    @Environment(\.readFocused) private var focused

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .environment(\.readParent, number)
            .environment(\.readFocused, false)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: ReadParts.self,
                        value: [
                            ReadPart(
                                number: number,
                                role: role,
                                name: name,
                                states: states,
                                frame: proxy.frame(in: .named(SurfaceReading.space)),
                                parent: parent,
                                focused: focused
                            )
                        ]
                    )
                }
            )
    }

    // MARK: - Private
    private static func next() -> Int {
        last += 1
        return last
    }
}
