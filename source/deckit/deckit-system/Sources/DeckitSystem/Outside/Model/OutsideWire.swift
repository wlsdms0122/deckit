//
//  OutsideWire.swift
//  DeckitSystem
//
//  Created by JSilver on 12/3/26.
//

import Foundation
import Deck
import DeckitWire

// Between a party on a transport connection that arrived from outside and main: JSON-RPC 2.0, a message a line. Once
// the core verified its key the party is a run of its principal's job, and what it asks and is told is what a run's
// page asks and is told, by another name: the principal and the run are never in a message, the transport connection
// says both.
enum OutsideWire {
    // What a run asks by a method: the channel that carries it, whether main adds the run's number as `run`, and the
    // fields main adds besides.
    struct Method {
        let channel: Channel
        let run: Bool
        let adding: [JSONName: JSONValue]

        init(_ channel: Channel, run: Bool = false, adding: [JSONName: JSONValue] = [:]) {
            self.channel = channel
            self.run = run
            self.adding = adding
        }
    }

    // JSON-RPC's codes, as the core answers them.
    enum Code {
        static let invalidRequest = -32600
        static let methodNotFound = -32601
        static let notInitialized = -32002
        static let failed = -32803
    }

    // MARK: - Property
    // The version of this protocol.
    static let version = 1
    // How long a line may be, in bytes: before the party is verified, and after.
    static let limitBefore = 4096
    static let limitAfter = 1_048_576
    // What a party is told while its admission waits for an answer, before `authenticate` answers.
    static let asking = "attach/asking"

    // What a run asks, each channel by its method.
    static let asked: [String: Method] = [
        "runner/started": Method(Channels.DeckitRunner.started, run: true, adding: ["summary": .object([:])]),
        "runner/problem": Method(Channels.DeckitRunner.problem, run: true),
        "runner/quit": Method(Channels.DeckitRunner.quit, run: true),
        "connection/begin": Method(Channels.DeckitConnection.begin, run: true),
        "connection/end": Method(Channels.DeckitConnection.end, run: true),
        "connection/reach": Method(Channels.DeckitConnection.reach, run: true),
        "connection/release": Method(Channels.DeckitConnection.releaseReach, run: true),
        "connection/call": Method(Channels.DeckitConnection.call, run: true),
        "connection/let-go": Method(Channels.DeckitConnection.release, run: true),
        "event/listen": Method(Channels.DeckitEvent.listen, run: true),
        "event/emit": Method(Channels.DeckitEvent.emit, run: true),
        "record/read": Method(Channels.DeckitRecord.readRecord),
        "record/write": Method(Channels.DeckitRecord.writeRecord),
        "record/remove": Method(Channels.DeckitRecord.removeRecord),
        "record/keys": Method(Channels.DeckitRecord.recordKeys),
        "seat/input": Method(Channels.DeckitSeat.input),
        "seat/read": Method(Channels.DeckitSeat.read),
        "seat/watch": Method(Channels.DeckitSeat.watch)
    ]

    // What a run is told and asked, each method by its channel's name.
    static let told: [String: String] = [
        Channels.DeckitRunner.stop.name: "runner/stop",
        Channels.DeckitConnection.connect.name: "connection/connect",
        Channels.DeckitConnection.connected.name: "connection/connected",
        Channels.DeckitConnection.unreached.name: "connection/unreached",
        Channels.DeckitConnection.disconnected.name: "connection/disconnected",
        Channels.DeckitConnection.called.name: "connection/called",
        Channels.DeckitConnection.released.name: "connection/let-go",
        Channels.DeckitEvent.event.name: "event/deliver",
        Channels.DeckitSeat.output.name: "seat/output"
    ]
}
