//
//  FilesDropModifier.swift
//  DeckitKit
//
//  Created by JSilver on 12/18/26.
//

import SwiftUI
import UniformTypeIdentifiers

// Takes files dropped on the view from outside the app and hands their paths to `drop`, telling `targeted` while
// files are held over it; in a surface, the view is laid as a target of the drags of files the shell carries.
struct FilesDropModifier: ViewModifier {
    // MARK: - Property
    let drop: FilesDrop
    let targeted: (Bool) -> Void
    @State private var isTargeted = false
    @State private var id = UUID()

    // MARK: - Public
    func body(content: Content) -> some View {
        content
            .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                drop.take(providers)
            }
            .onChange(of: isTargeted) { _, now in
                targeted(now)
            }
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: FilesDropTargets.self,
                        value: [
                            FilesDropTarget(
                                id: id,
                                frame: proxy.frame(in: .named(SurfaceReading.space)),
                                targeted: targeted,
                                dropped: drop.hand
                            )
                        ]
                    )
                }
            )
    }
}
