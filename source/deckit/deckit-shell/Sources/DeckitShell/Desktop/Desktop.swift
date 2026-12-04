//
//  Desktop.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import Foundation
import Deck
import DeckitSystem

// Where the desktop lays its pages: a stage `size` big, laid bottom to top, heard as it resizes.
@MainActor
public protocol DesktopStage: AnyObject {
    var size: Size { get }
    func lay(_ layers: [Stage.Layer])
    @discardableResult
    func whenResized(_ listener: @escaping () -> Void) -> () -> Void
}

extension Stage: DesktopStage {}

// The desktop in the host window, the local seat's view of it, as large as the stage it is laid on: each mod's page
// with a window there at its front window, taking no pointer, so what its overlay draws for a window lands over it,
// then each normal window in the seat's order, its frame, its content under the title bar of a titled one and its
// buttons over it, then the overlay of each page laid that shows anything (Overlay.withOverlays). A window opens where
// its mod left the window of its name, or cascaded from the key window, or from the front window where none is key, at
// its size no smaller than its minimum, brought forward as orderFront brings it. The frames the windows were left at
// are kept in `state`, by mod and name with the level they were left at, read once it is, and the desktop goes on with
// them whether it keeps them or refuses the write. Its content hears its state as it changes (`onState`), a window that
// resigns key before one that becomes key, and listeners hear each change (`onChange`).
@MainActor
public final class Desktop {
    // MARK: - Property
    // What a window's content is told of it: `shown` on the screen, `key` while it holds the keyboard, its size, the
    // title bar over it where the content is under none of the shell's, and the room a panel window has in the bar.
    public struct State: Equatable {
        public let shown: Bool
        public let key: Bool
        public let width: Double
        public let height: Double
        public let titleBar: Layout.Guide?
        public let room: Size?
    }

    // A window as the host reads it.
    public struct Seen: Equatable {
        public let id: Int
        public let mod: String
        public let name: String?
        public let frame: Rect
        public let key: Bool
        public let minimized: Bool
    }

    @MainActor
    private final class Window {
        let id: Int
        let mod: String
        let name: String?
        let bar: Layout.Bar
        weak var page: (any StagePage)?
        var content: (any StagePage)?
        var title: String
        var told: State?
        let frame: WindowFrame
        let buttons: WindowButtons

        init(
            id: Int,
            mod: String,
            name: String?,
            bar: Layout.Bar,
            page: (any StagePage)?,
            title: String,
            hand: Desktop
        ) {
            self.id = id
            self.mod = mod
            self.name = name
            self.bar = bar
            self.page = page
            self.title = title
            frame = WindowFrame(id, bar: bar, hand: hand)
            buttons = WindowButtons(id, bar: bar, hand: hand)
        }
    }

    // A panel window in the bar: never key, never minimized, its frame where Layout.panelsIn stands it.
    private final class Panel {
        let id: Int
        let mod: String
        let name: String?
        var size: Size
        var content: (any StagePage)?
        var told: State?

        init(id: Int, mod: String, name: String?, size: Size) {
            self.id = id
            self.mod = mod
            self.name = name
            self.size = size
        }
    }

    // The seat at the host window, and the one space the windows are in.
    static let local = "local"
    private static let space = 0
    // The key the frames are kept by, and the level a window here is left at.
    private static let framesKey = "window-frames"
    private static let level = "normal"

    // `onState(id, state)`: the content of the window `id` hears its state.
    public var onState: (Int, State) -> Void = { _, _ in }
    // `onCloseAsked(id)`: the person clicked the window's close button; the window closes as its owner closes it.
    public var onCloseAsked: (Int) -> Void = { _ in }
    // The height of the bar the host lays over the stage's top, which the desktop lies under.
    public var bar: Double = 0 {
        didSet { resized() }
    }
    // What the person set a double click on a title bar to do: zoom, minimize, or nothing.
    public var actionOnDoubleClick: () -> Layout.Button? = { .zoom }
    private let stage: any DesktopStage
    private let overlay: Overlay
    private var manager = WindowManager<String, Int, Int>()
    private var activation = Activation<String, String>()
    private var windows: [Int: Window] = [:]
    private var panels: [Panel] = [] // in the order they opened
    private let state: KeptState
    private var frames: JSONValue? // mod -> window name -> the frame it was left at, as kept, once read
    private var listeners: [Int: () -> Void] = [:]
    private var listened = 0

    // Where the normal windows show: the stage under the host's bar.
    private var area: Rect {
        Rect(x: 0, y: bar, width: stage.size.width, height: max(0, stage.size.height - bar))
    }

    // MARK: - Initializer
    public init(stage: any DesktopStage, overlay: Overlay, state: KeptState) {
        self.stage = stage
        self.overlay = overlay
        self.state = state
        manager.addSeat(Self.local, space: Self.space)
        activation.addSeat(Self.local)
        stage.whenResized { [weak self] in self?.resized() }
        _ = overlay.onChange { [weak self] _ in self?.layout() }
    }

    // MARK: - Public
    // The normal window `id` of the mod `mod`, its mod's page `page` laid under it, `size` big (Layout.placed), its
    // content under `bar`.
    public func open(
        _ id: Int,
        mod: String,
        name: String?,
        page: (any StagePage)?,
        size: Size,
        minimum: Size,
        bar: Layout.Bar,
        title: String,
        activates: Bool
    ) {
        let key = manager.keyOf(Self.local).flatMap(manager.frameOf)
        let after = key ?? manager.viewOf(Self.local).last?.frame
        let twin = windows.values.contains { $0.mod == mod && $0.name == name }
        let restored = twin ? nil : name.flatMap { name in leftAt(mod, name) }
        let least = Layout.minimumOf(minimum, bar: bar)
        let sized = Size(width: max(size.width, least.width), height: max(size.height, least.height))
        let frame = Layout.placed(size: sized, restored: restored, after: after, desktop: area, bar: bar.height)
        windows[id] = Window(id: id, mod: mod, name: name, bar: bar, page: page, title: title, hand: self)
        manager.open(by: Self.local, id, frame: frame, minimum: least, space: Self.space)
        orderFront(id, activates: activates)
    }

    // The panel window `id` of the mod `mod`, `size` big, in the bar right of those opened before it.
    public func openPanel(_ id: Int, mod: String, name: String?, size: Size) {
        panels.append(Panel(id: id, mod: mod, name: name, size: size))
        update()
    }

    // The content the window's mod opened in it.
    public func setContent(_ id: Int, _ content: any StagePage) {
        windows[id]?.content = content
        panel(id)?.content = content
        update()
    }

    public func close(_ id: Int) {
        if panel(id) != nil {
            panels.removeAll { $0.id == id }
            return update()
        }
        guard let window = windows.removeValue(forKey: id) else { return }
        window.frame.close()
        window.buttons.close()
        manager.close(by: Self.local, id)
        if !windows.values.contains(where: { $0.mod == window.mod }) { activation.cancelAttention(window.mod) }
        update()
    }

    // In front, and the key window unless `activates` is false, where its mod may activate; where it may not, right
    // behind the key window, not key, its mod asking for attention unless `activates` is false.
    public func orderFront(_ id: Int, activates: Bool = true) {
        guard let window = windows[id] else { return }
        if activation.mayActivate(Self.local, window.mod) {
            manager.orderFront(by: Self.local, id, activates: activates)
        } else {
            manager.orderBehindKey(by: Self.local, id)
            if activates, manager.keyOf(Self.local) != nil { activation.requestAttention(Self.local, window.mod) }
        }
        update()
    }


    // The person's input reached `mod`, or no mod.
    public func input(_ mod: String?) {
        activation.input(Self.local, mod)
        update()
    }

    public func minimize(_ id: Int) {
        manager.minimize(by: Self.local, id)
        update()
    }

    // The window fills the tile area, or a zoomed one goes back to the frame it had.
    public func zoom(_ id: Int) {
        manager.zoom(by: Self.local, id, area: Layout.tiledIn(area))
        remember(id)
        update()
    }

    // `size` big, its top left where it was as far as its title bar stays in reach; a panel window stood in the bar
    // again.
    public func resize(_ id: Int, _ size: Size) {
        if let panel = panel(id) {
            panel.size = size
            return update()
        }
        guard let window = windows[id], let frame = manager.frameOf(id) else { return }
        manager.setFrame(by: Self.local, id, Layout.sizedIn(frame, size: size, desktop: area, bar: window.bar.height))
        remember(id)
        update()
    }

    public func setTitle(_ id: Int, _ title: String) {
        windows[id]?.title = title
        update()
    }

    public func titleOf(_ id: Int) -> String? {
        windows[id]?.title
    }

    public func isKey(_ id: Int) -> Bool {
        manager.keyOf(Self.local) == id
    }

    public func state(of id: Int) -> State? {
        if let at = panels.firstIndex(where: { $0.id == id }) {
            let frame = panelFrames()[at]
            // The host's bar has no controls of its own.
            let room = Layout.roomsIn(panels.map(\.size), width: stage.size.width, bar: bar, controls: 0)[at]
            return State(shown: true, key: false, width: frame.width, height: frame.height, titleBar: nil, room: room)
        }
        guard let window = windows[id] else { return nil }
        let frame = manager.frameOf(id)
        return State(
            shown: manager.isShown(id),
            key: isKey(id),
            width: frame?.width ?? 0,
            height: frame?.height ?? 0,
            titleBar: Layout.guideOf(window.bar),
            room: nil
        )
    }

    // The normal windows in the local seat's order, back to front.
    public func windowsNow() -> [Seen] {
        manager.orderOf(Self.local).compactMap { id in
            guard let window = windows[id], let frame = manager.frameOf(id) else { return nil }
            let minimized = manager.isMinimized(Self.local, id)
            return Seen(id: id, mod: window.mod, name: window.name, frame: frame, key: isKey(id), minimized: minimized)
        }
    }

    // The panel windows in the bar, in the order they opened.
    public func panelsNow() -> [Seen] {
        zip(panels, panelFrames()).map { panel, frame in
            Seen(id: panel.id, mod: panel.mod, name: panel.name, frame: frame, key: false, minimized: false)
        }
    }

    // The mod active at the desktop, and the mods that ask for the person's attention.
    public var active: String? { activation.activeOf(Self.local) }
    public var attention: [String] { activation.attentionOf(Self.local) }

    // Whether a frame a window of `mod` was left at is kept.
    public func keepsFramesOf(_ mod: String) -> Bool {
        kept()[mod] != nil
    }

    // Forgotten once the state has kept that; throws where it refused the write.
    public func forgetFramesOf(_ mod: String) async throws {
        guard keepsFramesOf(mod) else { return }
        var next = Self.members(kept())
        next[JSONName(mod)] = nil
        try await state.write(Self.framesKey, .object(next))
        frames = .object(next)
    }

    // Heard each time the windows change: answers its off.
    @discardableResult
    public func onChange(_ listener: @escaping () -> Void) -> () -> Void {
        listened += 1
        let key = listened
        listeners[key] = listener

        return { [weak self] in self?.listeners[key] = nil }
    }

    // MARK: - Private
    // Laid again, the contents told their state, and each listener.
    private func update() {
        activation.setActive(Self.local, manager.keyOf(Self.local).flatMap { windows[$0]?.mod })
        layout()
        tell()
        for listener in listeners.values { listener() }
    }

    private func layout() {
        let view = manager.viewOf(Self.local).compactMap { laid in windows[laid.id].map { ($0, laid.frame) } }
        var fronts: [ObjectIdentifier: (page: any StagePage, frame: Rect)] = [:]
        var pages: [ObjectIdentifier] = []
        for (window, frame) in view {
            guard let page = window.page else { continue }
            let key = ObjectIdentifier(page)
            if fronts[key] == nil { pages.append(key) }
            fronts[key] = (page, frame)
        }
        let under = pages.compactMap { fronts[$0] }.map { Stage.Layer.page($0.page, rect: $0.frame, input: []) }
        let key = manager.keyOf(Self.local)
        let windows = view.flatMap { window, frame in framed(window, at: frame, key: window.id == key) }
        let inBar = zip(panels, panelFrames()).flatMap { panel, frame in
            [.material(.popover, rect: frame, cornerRadius: Layout.panelRadius(frame))]
                + (panel.content.map { [Stage.Layer.page($0, rect: frame)] } ?? [])
        }
        stage.lay(overlay.withOverlays(under + windows + inBar))
    }

    // The frames of the panel windows in the bar, in the order they opened.
    private func panelFrames() -> [Rect] {
        Layout.panelsIn(panels.map(\.size), width: stage.size.width, bar: bar)
    }

    private func panel(_ id: Int) -> Panel? {
        panels.first { $0.id == id }
    }

    // A window as it is laid: its frame, taking a press on the window and on the reaches that resize it, its content,
    // and its buttons over the content.
    private func framed(_ window: Window, at frame: Rect, key: Bool) -> [Stage.Layer] {
        let parts = Layout.partsOf(frame)
        let reaches = window.bar.enabled[.zoom] == true ? parts.edges.map(\.rect) : []
        window.frame.draw(frame: frame, title: window.title, key: key)
        window.buttons.draw(key: key)
        let room = WindowButtons.roomOf(window.bar)
        let content = window.content.map { Stage.Layer.page($0, rect: Layout.contentOf(frame, bar: window.bar)) }
        let laid: [Stage.Layer?] = [
            .page(window.frame, rect: parts.rect, input: [parts.window] + reaches),
            content,
            .page(window.buttons, rect: Rect(x: frame.x, y: frame.y, size: room.size), input: room.input)
        ]
        return laid.compactMap { $0 }
    }

    // Each content told its state as it changed: one that resigns key first.
    private func tell() {
        var told: [(id: Int, state: State)] = []
        for panel in panels where panel.content != nil {
            guard let state = state(of: panel.id), state != panel.told else { continue }
            panel.told = state
            told.append((panel.id, state))
        }
        for id in windows.keys.sorted() {
            guard let window = windows[id], window.content != nil, let state = state(of: id), state != window.told
            else { continue }
            let resigns = window.told?.key == true && !state.key
            window.told = state
            if resigns { told.insert((id, state), at: 0) } else { told.append((id, state)) }
        }
        for (id, state) in told { onState(id, state) }
    }

    // The frame the window was left at, by its mod and its name: zoomed, the one zoom left.
    private func remember(_ id: Int) {
        guard let window = windows[id], let name = window.name, let frame = manager.standardFrameOf(id) else { return }
        var mods = Self.members(kept())
        var names = Self.members(mods[JSONName(window.mod)] ?? .null)
        names[JSONName(name)] = .object([
            "level": .string(Self.level),
            "x": .number(frame.x),
            "y": .number(frame.y),
            "width": .number(frame.width),
            "height": .number(frame.height)
        ])
        mods[JSONName(window.mod)] = .object(names)
        let next = JSONValue.object(mods)
        frames = next
        Task { [state] in try? await state.write(Self.framesKey, next) }
    }

    // The frame the window `name` of `mod` was left at, where it was left a normal window.
    private func leftAt(_ mod: String, _ name: String) -> Rect? {
        guard let left = kept()[mod]?[name], left["level"]?.string == Self.level,
            let x = left["x"]?.finite, let y = left["y"]?.finite,
            let width = left["width"]?.finite, let height = left["height"]?.finite
        else { return nil }

        return Rect(x: x, y: y, width: width, height: height)
    }

    // The frames as kept, read once the state is.
    private func kept() -> JSONValue {
        if frames == nil, state.isRead { frames = state.read(Self.framesKey) ?? .object([:]) }
        return frames ?? .object([:])
    }

    private static func members(_ value: JSONValue) -> [JSONName: JSONValue] {
        guard case let .object(members) = value else { return [:] }
        return members
    }

    // The windows kept where their title bar can be reached on the desktop as it changes size.
    private func resized() {
        let area = area
        manager.retake(area: Layout.tiledIn(area)) { id, frame in
            Layout.kept(frame, desktop: area, bar: windows[id]?.bar.height ?? Layout.titleBarHeight)
        }
        update()
    }
}

// The person's hand on a normal window, as the frame takes it and as a driver gives it: none on a window minimized or
// gone. Each reaches the window's mod as the person's input and brings the window in front as the key window first.
extension Desktop: FrameHand {
    // A press in the window.
    public func press(_ id: Int) {
        byHand(id) { _ in }
    }

    // A click of the button `button` of its title bar, where it acts: close asks the window's owner to close it.
    public func click(_ id: Int, _ button: Layout.Button) {
        byHand(id) { window in clicked(window, button) }
    }

    // A drag of its title bar by `by`, let go: its edges land on those they come within Layout.snap of, under the
    // host's bar; a tiled one leaves its tile as it starts to move, at the frame it had, the pointer held where it
    // grabbed it across the title bar. Let go with the pointer at a side of the tile area, a resizable window takes
    // the tile there; otherwise it is left where its title bar can be reached.
    public func move(_ id: Int, by: Point) {
        byHand(id) { window in
            guard var from = manager.frameOf(id) else { return }
            var grab = Point(x: (from.width / 2).rounded(), y: (window.bar.height / 2).rounded())
            if by != Point(x: 0, y: 0), manager.tileNameOf(id) != nil, let before = manager.standardFrameOf(id) {
                let across = (grab.x * before.width / from.width).rounded()
                from = Rect(x: from.x + grab.x - across, y: from.y, width: before.width, height: before.height)
                grab.x = across
                manager.untile(by: Self.local, id, frame: from)
            }
            let tileArea = Layout.tiledIn(area)
            let goes = Rect(x: from.x + by.x, y: from.y + by.y, width: from.width, height: from.height)
            let sides: Set<Layout.Side> = [.top, .bottom, .left, .right]
            let snapped = Layout.snapped(goes, sides: sides, others: others(id), area: tileArea)
            let frame = Layout.underBar(snapped, desktop: area, moved: true)
            let pointer = Point(x: from.x + grab.x + by.x, y: from.y + grab.y + by.y)
            if window.bar.enabled[.zoom] == true, let tile = Layout.dropAt(pointer, area: tileArea) {
                manager.tile(by: Self.local, id, tile, frame: Layout.tileOf(tile, area: tileArea))
            } else {
                manager.setFrame(by: Self.local, id, Layout.kept(frame, desktop: area, bar: window.bar.height))
            }
            remember(id)
        }
    }

    // A drag of its edge or corner `edge` by `by`, let go: the sides it moves land on the edges they come within
    // Layout.snap of, under the host's bar, never below the window's minimum, the window kept where its title bar can
    // be reached. A window that is not resizable takes none.
    public func resize(_ id: Int, edge: Layout.Edge, by: Point) {
        byHand(id) { window in
            guard window.bar.enabled[.zoom] == true, let from = manager.frameOf(id) else { return }
            let minimum = manager.minimumOf(id) ?? Layout.minimum
            let resized = Layout.resized(from, edge: edge, dx: by.x, dy: by.y, minimum: minimum)
            let met = Layout.snapped(
                resized,
                sides: edge.sides,
                others: others(id),
                area: Layout.tiledIn(area),
                minimum: minimum
            )
            let frame = Layout.underBar(met, desktop: area, moved: false)
            manager.setFrame(by: Self.local, id, Layout.kept(frame, desktop: area, bar: window.bar.height))
            remember(id)
        }
    }

    // A double click on its title bar does what the person set it to, where the window's button for it acts.
    public func doubleClick(_ id: Int) {
        byHand(id) { window in
            guard let action = actionOnDoubleClick(), action != .close else { return }
            clicked(window, action)
        }
    }

    private func byHand(_ id: Int, _ handler: (Window) -> Void) {
        guard let window = windows[id], !manager.isMinimized(Self.local, id) else { return }
        activation.input(Self.local, window.mod)
        manager.orderFront(by: Self.local, id)
        handler(window)
        update()
    }

    private func clicked(_ window: Window, _ button: Layout.Button) {
        guard window.bar.enabled[button] == true else { return }
        switch button {
        case .close: onCloseAsked(window.id)
        case .minimize: manager.minimize(by: Self.local, window.id)
        case .zoom:
            manager.zoom(by: Self.local, window.id, area: Layout.tiledIn(area))
            remember(window.id)
        }
    }

    // The frames of the other windows on the desktop.
    private func others(_ id: Int) -> [Rect] {
        manager.viewOf(Self.local).filter { $0.id != id }.map(\.frame)
    }
}
