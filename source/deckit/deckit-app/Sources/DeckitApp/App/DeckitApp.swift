//
//  DeckitApp.swift
//  DeckitApp
//
//  Created by JSilver on 12/6/26.
//

import AppKit
import Foundation
import Deck
import Deckit
import DeckitSystem
import DeckitWeb
import DeckitShell

// Deckit.app: deckit connected over the app's configuration, with the shell on the stage of the host window, and the
// menu bar. Closing the host window leaves the app running; quitting ends every mod's run first.
// With DECKIT_INACTIVE=1 the app never becomes the active one: no Dock icon or menu bar of its own, its host window
// off every screen and never key, what its pages download in the data folder.
// With DECKIT_DRIVER=<port> it answers a driver on that port of the loopback address (Driver).
@main
@MainActor
final class DeckitApp: NSObject, NSApplicationDelegate {
    // MARK: - Property
    private static var running: DeckitApp?

    private let configuration: Configuration
    private let inactive: Bool
    private let driverPort: UInt16?
    private var window: HostWindow?
    private var deckit: Connected?
    private var shell: Attach?
    private var driver: Driver?
    private var quitting = false
    private let instance: AppInstance
    private var terminating: DispatchSourceSignal?

    // MARK: - Initializer
    init(configuration: Configuration, inactive: Bool, driverPort: UInt16?) {
        self.configuration = configuration
        self.inactive = inactive
        self.driverPort = driverPort
        instance = AppInstance(data: configuration.data, inactive: inactive)
    }

    // MARK: - Public
    static func main() {
        let environment = ProcessInfo.processInfo.environment
        let resources = Bundle.main.resourceURL ?? Bundle.main.bundleURL
        let app = DeckitApp(
            configuration: Configuration(environment: environment, resources: resources),
            inactive: environment["DECKIT_INACTIVE"] == "1",
            driverPort: environment["DECKIT_DRIVER"].flatMap { port in UInt16(port) }
        )
        running = app
        // The app is made before the lock is waited for, as the instance that started it waits until it is.
        if app.inactive { NSApplication.shared.setActivationPolicy(.accessory) }
        app.instance.take { [weak app] in
            guard let app, !app.inactive else { return }
            app.window?.show()
        }
        NSApplication.shared.delegate = app
        NSApplication.shared.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = NSMenu.menuBar()
        terminating = Self.quitOnTerminate()
        do {
            let deckit = try connect()
            self.deckit = deckit
            Task {
                do {
                    try await deckit.whenStarted()
                    if let web = try await deckit.web() {
                        shell?.bind(web)
                        driver?.web = web
                    }
                } catch {
                    NSLog("[deckit] did not start: \(error)")
                }
            }
        } catch {
            NSLog("[deckit] could not connect: \(error)")
            NSApp.quit()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !inactive { window?.show() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !quitting else { return .terminateNow }
        quitting = true
        Task {
            await deckit?.quit()
            await instance.end()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    // MARK: - Private
    private func connect() throws -> Connected {
        let resources = configuration.resources
        let library = resources.appending(path: "deckit", directoryHint: .isDirectory)
        let described = try JSONDecoder().decode(
            [String: JSONValue].self,
            from: Data(contentsOf: library.appending(path: "deckit.json"))
        )
        let version = described["version"].flatMap(Self.text) ?? ""
        let written = described["api"].flatMap(Self.text) ?? ""
        guard let api = Version(written) else { throw CallError("\(written) is no version") }
        let script = try String(contentsOf: resources.appending(path: "preload.js"), encoding: .utf8)
        let reader = try String(contentsOf: resources.appending(path: "reader.js"), encoding: .utf8)
        let data = configuration.data
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let downloads = inactive
            ? data.appending(path: "downloads", directoryHint: .isDirectory)
            : URL.downloadsDirectory
        try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        let about = (name: "Deckit", version: version)
        // The machine's own, inactive the one held.
        let machine = HeldMachine(app: about, instance: instance)
        let floating: any MachineFloating & MachineScreen = if inactive { machine } else {
            FloatingPanels(screen: Screens())
        }
        let folders: any MachineFolders = if inactive { machine } else { FolderPanel() }
        let reveal: any MachineReveal = if inactive { machine } else { FileViewer() }
        let keys: any MachineKeys = if inactive { machine } else { HotKeys() }
        let clipboard: any MachineClipboard = if inactive { machine } else { Pasteboard() }
        let notifications: any MachineNotifications = if inactive { machine } else { AppNotifications() }
        let opening: any MachineOpening = if inactive { machine } else { Workspace() }
        let app: any MachineApp = if inactive { machine } else { AppAbout(app: about, instance: instance) }
        let sitting: any MachineSitting = if inactive { machine } else { SittingAlert() }
        let key = try Self.key(in: data)
        let stage = makeStage()
        let dialogs = PageDialogs()
        let attach = Attach(folders: folders, reveal: reveal, floating: floating, keys: keys, stage: stage)
        attach.desktop.controls = HostWindow.bar.controlsWidth
        attach.desktop.bar = HostWindow.bar.height
        let maker = PageMaking(
            storage: ModStorage(key: key, id: configuration.id),
            script: script,
            reader: reader,
            dialogs: dialogs
        )

        let deckit = Connected.connect(
            machine: Connected.Machine(
                clipboard: clipboard,
                notifications: notifications,
                opening: opening,
                app: app,
                sitting: sitting,
                transport: SocketTransport(),
                dialogs: dialogs,
                keeping: WebKeptFile(data: data),
                reaching: nil,
                maker: maker
            ),
            config: Connected.Config(
                id: configuration.id,
                name: "Deckit",
                api: api,
                key: key,
                version: version,
                source: described["source"].flatMap(Self.text) ?? ""
            ),
            folders: Connected.Folders(home: configuration.home, ship: try configuration.ship, downloads: downloads),
            web: true,
            reader: reader,
            mainProcess: true,
            layers: [attach.layer],
            permissions: Attach.permissions,
            fields: Attach.fields
        )
        try attach.bind(deckit.channels)
        try attach.serve(deckit)
        attach.input.start()
        attach.onTitled = { [weak self] title in self?.window?.title = title }
        shell = attach
        if let driverPort {
            let driver = Driver(
                port: driverPort,
                desktop: attach.desktop,
                stage: stage,
                input: attach.input,
                machine: machine,
                runs: { [weak deckit] in try await deckit?.runs().map(\.run) ?? [] },
                surfaceViews: { [weak attach] in attach?.surfaceViews ?? [:] }
            ) { maker.open }
            driver.host = window?.window
            driver.start()
            self.driver = driver
        }

        return deckit
    }

    // SIGTERM quits the app as a quit does, the mods stopping first; a second one while it quits ends it at once.
    private static func quitOnTerminate() -> DispatchSourceSignal {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler {
            MainActor.assumeIsolated { NSApp.quit() }
        }
        source.resume()
        return source
    }

    // A stage that fills the host window. Inactive, the window is off every screen, in front and never key, so that
    // the pages laid in it draw and run their animation frames.
    private func makeStage() -> Stage {
        let window = HostWindow(
            kind: .titled,
            size: CGSize(width: 1280, height: 800),
            title: "Deckit",
            activates: !inactive
        )
        if inactive {
            window.frame = CGRect(origin: CGPoint(x: -40000, y: -38000), size: window.frame.size)
            window.window.orderFrontRegardless()
        } else {
            window.show()
        }
        self.window = window
        let stage = Stage()
        stage.place(in: window)

        return stage
    }

    // The app's data key, kept in the data folder's `webkit-key` from its first start: the mods' data stores are named
    // under it.
    private static func key(in data: URL) throws -> String {
        let file = data.appending(path: "webkit-key")
        if let kept = try? String(contentsOf: file, encoding: .utf8) {
            return kept.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let key = UUID().uuidString
        try key.write(to: file, atomically: true, encoding: .utf8)

        return key
    }

    private static func text(_ value: JSONValue) -> String? {
        guard case let .string(text) = value else { return nil }
        return text
    }
}
