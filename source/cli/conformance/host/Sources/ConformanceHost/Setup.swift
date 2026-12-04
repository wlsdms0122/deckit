//
//  Setup.swift
//  ConformanceHost
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import Deckit
import DeckitSystem

// What the runner writes of the case's [host] before each start (conformance/run.js): the members this host reads.
struct Setup: Decodable {
    // MARK: - Property
    // The runner's port on the loopback address.
    let port: UInt16
    let id: String
    let base: String
    let api: String
    // The script every mod's page starts with, beside the host app's folder.
    let preload: String
    // The reader every document of a mod's page and of its surfaces starts with, beside the host app's folder.
    let reader: String
    let home: String
    // The host app's own folder of data.
    let electron: String
    let downloads: String
    // The clipboard, a file of the run's.
    let clipboard: String
    // The app the machine has for each scheme.
    let apps: [String: String]
    // The folders the person chooses in each dialog of folders.
    let chosen: [String]
    // The host app's look, light or dark.
    let appearance: String
    // The height of the bar the host window lays over the desktop's top, where the case names one.
    let bar: Double?
    // The chords the machine does not give the host app outside it.
    let unavailable: [JSONValue]?
    let fields: [String]
    let mainProcess: Bool
    let permissions: [Permission]
    let ship: [ShippedMod]
    let sources: [String]

    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
