//
//  Gestureless.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import WebKit

// WebKit's way to run a script that says whether it gives a user activation.
@objc protocol Gestureless {
    @objc(_evaluateJavaScript:withSourceURL:inFrame:inContentWorld:withUserGesture:completionHandler:)
    func evaluate(
        _ source: String,
        url: URL?,
        frame: WKFrameInfo?,
        world: WKContentWorld,
        gesture: Bool,
        completion: @escaping @Sendable (Any?, (any Error)?) -> Void
    )
}
