//
//  DeckitHandle.swift
//  DeckitKit
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitWire

// The deckit handle of one lifecycle, cut as it ends: each request a message on the channel a page's runner sends for
// the same member, refused with its `DeckitError`. A request of a cut handle is refused ENDED.
@MainActor
public final class DeckitHandle {
    // MARK: - Property
    public let id: String
    public let name: String
    public private(set) lazy var storage = Storage(records: Records(self), values: Values(self))
    public private(set) lazy var events = Events(self)
    public private(set) lazy var clipboard = Clipboard(self)
    public private(set) lazy var notifications = Notifications(self)
    public private(set) lazy var mods = Mods(self)
    public let exports: Exports
    public let dependencies: Dependencies

    let run: JSONValue
    let granted: Set<String>
    private let connection: Connection
    private var isCut = false

    // MARK: - Initializer
    init(
        id: String,
        name: String,
        connection: Connection,
        run: JSONValue,
        granted: Set<String>,
        exports: Exports,
        ends: Ends
    ) {
        self.id = id
        self.name = name
        self.exports = exports
        self.dependencies = Dependencies(ends)
        self.connection = connection
        self.run = run
        self.granted = granted
        exports.handle = self
    }

    // MARK: - Public
    // Ends the mod's own run: answered once its end is asked.
    public func quit() async throws {
        _ = try await ask(Channels.DeckitRunner.quit, ["run": run])
    }

    // What the app says of itself, as a page's `about()` answers it.
    public func about() async throws -> Value {
        Value(try await ask(Channels.DeckitRuntime.about, [:]))
    }

    // `url` handed the machine to open outside the app, the app that opens it brought forward unless `activates` is
    // false. A file URL is guarded by system.file-handlers; refused UNSUPPORTED_URL as the app refuses it.
    public func openExternal(_ url: String, activates: Bool = true) async throws {
        _ = try await ask(Channels.DeckitOpen.open, ["url": .string(url), "activates": .bool(activates)])
    }

    // The file address of an absolute path, each part escaped, so a space or a # stays part of the name; "" for a path
    // that is not absolute.
    public func fileURL(_ path: String) -> String {
        guard path.hasPrefix("/") else { return "" }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map { part in
            part.addingPercentEncoding(withAllowedCharacters: Self.unescaped) ?? ""
        }
        return "file://" + parts.joined(separator: "/")
    }

    // The absolute path of a file address on this machine, "" for any other.
    public func filePath(_ url: String) -> String {
        guard let address = URLComponents(string: url), address.scheme?.lowercased() == "file",
            ["", "localhost"].contains(address.host ?? ""),
            let path = address.percentEncodedPath.removingPercentEncoding, path.hasPrefix("/")
        else { return "" }
        return path
    }

    // MARK: - Internal
    // Cuts the handle: its listeners go, and the app is told it hears nothing more.
    func cut() {
        events.cut()
        notifications.cut()
        mods.cut()
        isCut = true
    }

    // An envelope the app told the run: an event, a notification's press or a change of mods goes to its listeners.
    func heard(_ channel: String, _ body: JSONValue) {
        guard !isCut else { return }
        let members: [JSONName: JSONValue] = if case let .object(members) = body { members } else { [:] }
        switch channel {
        case Channels.DeckitEvent.event.name:
            guard case let .string(name)? = members["name"] else { return }
            let args: [Value] = if case let .array(args)? = members["args"] { args.map(Value.init) } else { [] }
            events.deliver(name, args)

        case Channels.DeckitNotification.pressed.name:
            guard case let .string(id)? = members["id"] else { return }
            notifications.pressed(id)

        case Channels.DeckitMods.modsChanged.name:
            mods.changed()

        default:
            break
        }
    }

    func ask(_ channel: Channel, _ body: [JSONName: JSONValue]) async throws -> JSONValue {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try await connection.ask(channel.name, .object(body))
    }

    // What the app answers at once, the main actor held until then, as a page's sync ask holds the page.
    func askSync(_ channel: Channel, _ body: [JSONName: JSONValue]) throws -> JSONValue {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        return try connection.askSync(channel.name, .object(body))
    }

    func tell(_ channel: Channel, _ body: [JSONName: JSONValue]) throws {
        guard !isCut else { throw DeckitError.call("ENDED", "the handle's lifecycle has ended") }
        connection.send(.tell(channel: channel.name, body: .object(body)))
    }

    // MARK: - Private
    // What encodeURIComponent leaves as it is.
    private static let unescaped = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()"
    )
}
