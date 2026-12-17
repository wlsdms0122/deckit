//
//  WindowContent.swift
//  DeckitKit
//
//  Created by JSilver on 12/16/26.
//

import AppKit
import SwiftUI

// What a window of a native mod shows: a SwiftUI view, or a view of AppKit's.
public enum WindowContent {
    case view(AnyView)
    case appKit(NSView)
}
