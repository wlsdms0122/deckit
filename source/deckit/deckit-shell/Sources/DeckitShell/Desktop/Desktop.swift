//
//  Desktop.swift
//  DeckitShell
//
//  Created by JSilver on 12/4/26.
//

import AppKit
import Deck
import DeckitSystem

// The desktop in the host window, the view of the seat it shows, as large as the stage it is laid on: each mod's page
// with a window there at its front window, taking no pointer, so what its overlay draws for a window lands over it, its
// overlay spread over the stage where that is a panel window, then each normal window in the seat's order, its frame,
// its content under the title bar of a titled one and its buttons over it, then the overlay of each page laid that
// shows anything (Overlay.withOverlays). A window opens where its mod left the window of its name, or cascaded from the
// key window, or from the front window where none is key, at its size no smaller than its minimum, brought forward as
// orderFront brings it. The frames the windows were left at are kept in `state`, by mod and name with the level they
// were left at, read once it is, and the desktop goes on with them whether it keeps them or refuses the write. A
// dialog asked of a window's content stands over that content (Dialogs), drawn over its buttons, answered by a key or
// a press (`onDialogAnswer`). Its content hears its state as it changes (`onState`), a window that resigns key before
// one that becomes key, and listeners hear each change (`onChange`).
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

    // A child's view as the host reads it: the child, the mod and the name of the window it is laid in, and the rect it
    // is laid at on the screen, cut to the window's frame.
    public struct Child: Equatable {
        public let mod: String
        public let parent: String
        public let window: String?
        public let frame: Rect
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

    // The stage as last laid, in parts: the pages under the windows, each normal window's layers by its id, and what
    // is laid over them; with the pages spread over the stage.
    private struct Laid {
        let under: [Stage.Layer]
        let windows: [Int: [Stage.Layer]]
        let over: [Stage.Layer]
        let panels: [Int: [Stage.Layer]]
        let spreads: [ObjectIdentifier: Rect]
        let fronts: [ObjectIdentifier: Int] // the window each mod's page is laid at, by page
    }

    // Where a drag of a window is: pressed, moved, let go.
    public enum Phase: String {
        case began
        case changed
        case ended
    }

    @MainActor
    final class Window {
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
        let dialog = WindowDialog()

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

    // A panel window, never key, never minimized: in the bar, its frame where Layout.panelsIn stands it, or a view at
    // `place` or under `anchor`, where Anchored.standingOf stands it.
    final class Panel {
        let id: Int
        let mod: String
        let name: String?
        let place: Anchored.Place?
        let anchor: Anchor.Name?
        weak var page: (any StagePage)?
        var size: Size
        var content: (any StagePage)?
        var told: State?

        var isView: Bool { Anchored.isView(anchor: anchor, place: place) }

        init(
            id: Int,
            mod: String,
            name: String?,
            page: (any StagePage)?,
            place: Anchored.Place?,
            anchor: Anchor.Name?,
            size: Size
        ) {
            self.id = id
            self.mod = mod
            self.name = name
            self.page = page
            self.place = place
            self.anchor = anchor
            self.size = size
        }
    }

    // An overlay window, floating over every app's in a window of the machine's: never minimized nor zoomed, its frame
    // on the machine's screen.
    private final class Floating {
        let id: Int
        let mod: String
        let name: String?
        var frame: Rect
        let stage: any DesktopStage
        weak var page: (any StagePage)?
        var content: (any StagePage)?
        var laid: [Stage.Layer] = [] // what its stage lays under the overlays
        var told: State?

        init(id: Int, mod: String, name: String?, frame: Rect, stage: any DesktopStage, page: (any StagePage)?) {
            self.id = id
            self.mod = mod
            self.name = name
            self.frame = frame
            self.stage = stage
            self.page = page
        }
    }

    // The seat at the host window.
    public static let local = "local"
    // The key the frames are kept by, and the levels a window is left at: a normal window's, an overlay window's.
    private static let framesKey = "window-frames"
    private static let level = "normal"
    private static let floatingLevel = "overlay"
    // The shell's keys that click a button of the key window and those that tile it, by their id, and the button each
    // clicks or the tile each takes.
    private static let buttonKeys: [String: Layout.Button] = ["closeWindow": .close, "minimizeWindow": .minimize]
    // The keys that take the seat to the space beside its own, by their id, and the step each takes in the order.
    private static let spaceKeys: [String: Int] = ["nextSpace": 1, "previousSpace": -1]
    private static let tileKeys: [String: Layout.Tile] = [
        "tileLeft": .left,
        "tileRight": .right,
        "tileFill": .fill,
        "tileTopLeft": .topLeft,
        "tileTopRight": .topRight,
        "tileBottomLeft": .bottomLeft,
        "tileBottomRight": .bottomRight
    ]

    // `onState(id, state)`: the content of the window `id` hears its state.
    public var onState: (Int, State) -> Void = { _, _ in }
    // `onCloseAsked(id)`: the person clicked the window's close button; the window closes as its owner closes it.
    public var onCloseAsked: (Int) -> Void = { _ in }
    // Where the page of a dialog shows: the normal window it is of, and its rect in that window's content for a page
    // laid there, or nil for a page in no window.
    public typealias DialogPlace = () -> (id: Int, rect: Rect?)?

    // `onDialogAnswer(ask, answer)`: dialog `ask` is answered, by a key pressed to it or a press on its button.
    public var onDialogAnswer: (Int, Dialog<Int, Int>.Answer) -> Void = { _, _ in }
    // `onTitled(mod)`: the host app's window is titled anew by `mod`, the mod of the key window, an overlay window's
    // keyboard aside, or by the app where none is key.
    public var onTitled: (String?) -> Void = { _ in }
    // `put(page, event)`: a seat's event, `{ event, type, ..., source }`, put into `page`, a pointer's point from the
    // page's top left (entered).
    public var put: (any StagePage, [JSONName: JSONValue]) throws -> Void = { _, _ in }
    // `place(seat, ref)`: where the pointer of `seat` goes for what `ref` names, `at` the desktop's point at the middle
    // of what shows of it and `window` the window it is of, or nil; refused GONE for a ref that names nothing.
    public var place: (String, String) async throws -> (at: Point, window: Int?) = { _, _ in
        throw CallError("nothing read here has that ref", kind: "GONE", stage: "call")
    }
    // `children(mod)`: the children's views `mod`'s regions lay, each with the id of the window it is laid in and its
    // rect in that window's content; `onChildren(pages)`: the children's pages laid on screen, once each layout.
    public var children: (String) -> [(child: String, page: any StagePage, window: Int, rect: Rect)] = { _ in [] }
    public var onChildren: (Set<ObjectIdentifier>) -> Void = { _ in }
    // Whether a view is a web page's laid in a page, which takes the keyboard of its own (KeyboardGate).
    public var isLaid: (NSView) -> Bool = { _ in false }
    // The height of the bar the host lays over the stage's top, which the desktop lies under.
    public var bar: Double = 0 {
        didSet { resized() }
    }
    // The width the host's own controls take from the bar's left edge, which the panels in the bar lie after.
    public var controls: Double = 0 {
        didSet { resized() }
    }
    // What the person set a double click on a title bar to do: zoom, minimize, or nothing.
    public var actionOnDoubleClick: () -> Layout.Button? = { .zoom }
    // Whether the system asks for reduced motion, or nil until it is told: each window is there at once until it is.
    public var reducedMotion: Bool? {
        get { drawing.reduced }
        set { drawing.reduced = newValue }
    }
    // The custom properties on a page's root (Token's names) the desktop is drawn in: its windows' frames wear them.
    public var properties: [String: String] = Token.of(dark: true) {
        didSet {
            guard properties != oldValue else { return }
            look = FrameLook(properties)
            layout()
        }
    }
    private var look = FrameLook(Token.of(dark: true))
    public let stage: any DesktopStage
    private let machine: any MachineFloating & MachineScreen
    let overlay: Overlay
    var manager = WindowManager<String, Int, String>()
    var activation = Activation<String, String>()
    var showing = Showing<String, Int>() // which seats' screens each view is on
    var lastKey: [String: Int] = [:] // each seat's key window as the views were settled last
    var anchors: [Int: [Anchor]] = [:] // what each window's mod told, while the window is open
    private(set) var windows: [Int: Window] = [:]
    private(set) var panels: [Panel] = [] // in the order they opened
    private var floating: [Floating] = [] // back to front
    private var floatingKey: Int? // the overlay window with the keyboard, which the key window behind it gives up
    private var laidChildren: [Child] = [] // back to front, as last laid
    // The window a drag moves, the frame it had at the press, and where the press was in that frame.
    private var moving: (id: Int, from: Rect, grab: Point)?
    private var movingFloating: (id: Int, from: Rect)? // the overlay window a drag moves and its frame at the press
    private let clock: any DesktopClock
    private var drawing = Drawing<Int>()
    private(set) var dialogs = Dialogs<Int, Int>() // the dialogs up, by window
    private var placesOf: [Int: DialogPlace] = [:] // where the page of each dialog up shows, by ask
    private let dropMark = DropMark()
    private let seatCursors = SeatCursors()
    let following = Following()
    private var dropping: Layout.Tile? // the tile the window the hand moves takes let go now
    private var drops = Drawing<Int>() // the drop mark, by the times it was shown
    private var dropShown = 0
    private var inHand: Set<Int> = [] // the windows the hand moves or resizes, drawn where they are at once
    private var atOnce = false // every window drawn where it is at once, as the desktop changes size
    private var ticking = false // the next frame of the windows' motion is due
    let state: KeptState
    private var frames: JSONValue? // mod -> window name -> the frame it was left at, as kept, once read
    var spaces = Spaces() // the kept ones once read (readSpaces)
    var spacesRead = false
    var spacesTold: SpacesNow? // what the spaces' listeners were told of last
    var spaceListeners: [Int: () -> Void] = [:]
    private var listeners: [Int: () -> Void] = [:]
    var listened = 0
    private var titled: String? // the mod the host app's window was titled by last
    var hands: [String: Hand<Int, any StagePage>] = [:] { // each seat's, by its id
        didSet {
            seatCursors.cursors = cursors
            drawHandles()
        }
    }
    var waits: [String: Task<JSONValue, any Error>] = [:] // each seat's last event that waits its turn, by its id
    private var folding: Set<String> = [] // the seats the fold of whose cursor's name is due
    private(set) var colours = Colours<String>(Token.seatColours) // the colour each seat is told apart by
    private(set) var names: [String: String] = [:] // the name of each seat's user, by the seat's id
    // The seat whose view the host window shows in the local seat's place, the local seat following it; or nil.
    private(set) var followed: String?
    private var ending = false // the key that ended a following is down still: what it would do is not done
    private(set) var laidLayers: [Stage.Layer] = [] // back to front, as last laid
    // before overlays
    private var laidParts = Laid(under: [], windows: [:], over: [], panels: [:], spreads: [:], fronts: [:])
    private weak var focused: NSView? // the view given the keyboard last
    private weak var handed: NSView? // a web page laid in a page, while the keyboard is handed to it

    // Where the normal windows show: the stage under the host's bar.
    var area: Rect {
        Rect(x: 0, y: bar, width: stage.size.width, height: max(0, stage.size.height - bar))
    }

    // MARK: - Initializer
    // The overlay windows float in `machine`'s windows, on its screen; the windows' motion goes by `clock`.
    public init(
        stage: any DesktopStage,
        machine: any MachineFloating & MachineScreen,
        overlay: Overlay,
        state: KeptState,
        clock: any DesktopClock = MainClock()
    ) {
        self.stage = stage
        self.clock = clock
        self.machine = machine
        self.overlay = overlay
        self.state = state
        manager.addSeat(Self.local, space: spaces.first)
        activation.addSeat(Self.local)
        showing.addSeat(Self.local)
        colours.take(Self.local)
        stage.whenResized { [weak self] in self?.resized() }
        stage.whenPressed { [weak self] point in self?.pressedDesktop(by: Self.local, at: point) }
        stage.gate { [weak self] view, pressed in self?.mayTake(view, pressed) ?? true }
        _ = overlay.onChange { [weak self] _ in self?.layout() }
        following.onPress = { [weak self] in _ = self?.follow(nil) }
        following.onKey = { [weak self] down in _ = self?.unfollowed(down: down) }
        following.onMoved = { [weak self] point in self?.machinePointed(point) }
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
        readSpaces()
        let seat = activation.causeOf(mod) ?? Self.local
        let key = manager.keyOf(seat).flatMap(manager.frameOf)
        let after = key ?? manager.viewOf(seat).last?.frame
        let twin = windows.values.contains { $0.mod == mod && $0.name == name }
        let restored = twin ? nil : name.flatMap { name in leftAt(mod, name) }
        let least = Layout.minimumOf(minimum, bar: bar)
        let sized = Size(width: max(size.width, least.width), height: max(size.height, least.height))
        let frame = Layout.placed(size: sized, restored: restored, after: after, desktop: area, bar: bar.height)
        let window = Window(id: id, mod: mod, name: name, bar: bar, page: page, title: title, hand: self)
        window.dialog.keyed = { [weak self] key, text in self?.keyDialog(id, key: key, text: text) }
        window.dialog.pressed = { [weak self] from, to in self?.pressDialog(id, from: from, to: to) }
        windows[id] = window
        manager.open(by: seat, id, frame: frame, minimum: least, space: manager.spaceOfSeat(seat) ?? spaces.first)
        orderFront(id, activates: activates)
    }

    // The panel window `id` of the mod `mod`, its mod's page `page` laid under it, `size` big, in the bar right of
    // those opened before it, or a view at `place`: shown for every seat with `activates` false, else for the seat
    // its mod acts for.
    public func openPanel(
        _ id: Int,
        mod: String,
        name: String?,
        page: (any StagePage)? = nil,
        size: Size,
        place: Anchored.Place? = nil,
        anchor: Anchor.Name? = nil,
        activates: Bool = true
    ) {
        let panel = Panel(id: id, mod: mod, name: name, page: page, place: place, anchor: anchor, size: size)
        panels.append(panel)
        if panel.isView { showing.open(id, activates: activates, seat: activation.causeOf(mod)) }
        update()
    }

    // The overlay window `id` of `mod`, `size` big, floating at the frame a window of its name was left at as an
    // overlay window where that lies on a display, or else centred across the main display a fifth down it, given the
    // keyboard unless `activates` is false, where its mod may activate. `page` is the page of its mod.
    public func openFloating(
        _ id: Int,
        mod: String,
        name: String?,
        page: (any StagePage)? = nil,
        size: Size,
        activates: Bool
    ) {
        let main = machine.areas.first ?? Rect(x: 0, y: 0, width: 0, height: 0)
        let left = name.flatMap { name in leftAt(mod, name, level: Self.floatingLevel) }
            .map { left in Rect(x: left.x, y: left.y, size: size) }
        let lies = left.map { left in
            machine.areas.contains { area in
                left.x >= area.x && left.y >= area.y && left.x + left.width <= area.x + area.width
                    && left.y + left.height <= area.y + area.height
            }
        } ?? false
        let centred = Rect(
            x: main.x + ((main.width - size.width) / 2).rounded(),
            y: main.y + (main.height / 5).rounded(),
            size: size
        )
        let frame = lies ? left ?? centred : centred
        let stage = machine.float(id, at: frame)
        floating.append(Floating(id: id, mod: mod, name: name, frame: frame, stage: stage, page: page))
        orderFront(id, activates: activates)
    }

    // The content the window's mod opened in it.
    public func setContent(_ id: Int, _ content: any StagePage) {
        windows[id]?.content = content
        panel(id)?.content = content
        floatingOf(id)?.content = content
        update()
    }

    public func close(_ id: Int) {
        anchors[id] = nil
        if panel(id) != nil {
            panels.removeAll { $0.id == id }
            showing.close(id)
            return update()
        }
        if floatingOf(id) != nil {
            floating.removeAll { $0.id == id }
            if floatingKey == id { floatingKey = nil }
            machine.sink(id)
            return update()
        }
        guard let window = windows.removeValue(forKey: id) else { return }
        window.frame.close()
        window.buttons.close()
        drawing.forget(id)
        if moving?.id == id { endMove() }
        manager.close(by: Self.local, id)
        if !windows.values.contains(where: { $0.mod == window.mod }) { activation.cancelAttention(window.mod) }
        update()
    }

    // Brought forward for each seat, the local one first: in front, and its key window unless `activates` is false,
    // where its mod may activate for the seat; where it may not, right behind the seat's key window, not key, its mod
    // asking for the seat's attention unless `activates` is false, or in front where the seat has no key window. An
    // overlay window in front of the others, given the keyboard as a normal window is made key. A view is shown where
    // `activates` is true, and a panel window is left as it is otherwise.
    public func orderFront(_ id: Int, activates: Bool = true) {
        if panel(id) != nil {
            if activates { show(id) }
            return
        }
        if let one = floatingOf(id) {
            floating.removeAll { $0 === one }
            floating.append(one)
            if activates, activation.mayActivate(Self.local, one.mod) {
                floatingKey = id
                machine.focus(id)
            }
            return update()
        }
        guard let window = windows[id] else { return }
        for seat in manager.seatOrder {
            if activation.mayActivate(seat, window.mod) {
                if activates, seat == Self.local { floatingKey = nil }
                manager.orderFront(by: seat, id, activates: activates)
            } else {
                manager.orderBehindKey(by: seat, id)
                if activates, manager.keyOf(seat) != nil { activation.requestAttention(seat, window.mod) }
            }
        }
        update()
    }


    // Dialog `ask` of a page `place` places, of `kind`: up over the content of the normal window it is of, or over its
    // rect in that content for a page laid there, moved as the window or the page is, taking the keyboard where the
    // window is key. False where it stands nowhere, to be refused.
    public func askDialog(
        _ ask: Int,
        at place: @escaping DialogPlace,
        kind: Dialog<Int, Int>.Kind,
        message: String,
        value: String,
        from: String
    ) -> Bool {
        let window = place().flatMap { placed in windows[placed.id] }
        guard let window,
            dialogs.ask(ask, kind: kind, message: message, value: value, from: from, at: dialogAt(place)) != nil
        else { return false }
        placesOf[ask] = place
        update()
        if manager.keyOf(Self.local) == window.id { window.dialog.window?.makeFirstResponder(window.dialog) }
        return true
    }

    // Dialog `ask` is up no more, however it went: where it held the keyboard and none is left in its window, the
    // keyboard goes back to the window's content.
    public func withdrawDialog(_ ask: Int) {
        placesOf[ask] = nil
        guard let id = dialogs.of(ask)?.window, dialogs.withdraw(ask) else { return }
        update()
        guard let window = windows[id], dialogs.inWindow(id).isEmpty, let content = window.content?.view,
            let responder = window.dialog.window?.firstResponder as? NSView, responder.isDescendant(of: window.dialog)
        else { return }
        content.window?.makeFirstResponder(content)
    }

    // The keyboard handed to `view`, a web page laid in a page, as its page or a seat gives it.
    public func hand(_ view: NSView) {
        handed = view
        view.window?.makeFirstResponder(view)
        handed = nil
    }

    // A page shows somewhere else now: each dialog stands where its page shows.
    public func pagePlaced() {
        update()
    }

    // The person's input reached `mod`, or no mod; none of the desktop's while the host window follows a seat or the
    // key that ended it is down.
    public func input(_ mod: String?) {
        guard followed == nil, !ending else { return }
        activation.input(Self.local, mod)
        update()
    }

    // `from` asked `to`: `to` may activate where `from` may.
    public func request(from: String, to: String) {
        activation.request(from: from, to: to)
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

    // A press of the shell's key `key` by `seat`: Close Window and Minimize Window click that button of its key
    // window, Cycle Through Windows brings the back-most window of its mod in front for it, a tile's key tiles it,
    // Restore Window takes it out of its tile. The local seat's key window is none while an overlay window has its
    // keyboard. Answers whether the key is one of these.
    public func pressKey(_ key: String, by seat: String = Desktop.local) -> Bool {
        if seat == Self.local, unfollowed(down: true) { return true }
        if key == "closeWindow", putAway(seat) { return true }
        let window = (seat != Self.local || floatingKey == nil ? manager.keyOf(seat) : nil).flatMap { windows[$0] }
        if let button = Self.buttonKeys[key] {
            if let window { click(window.id, button, by: seat) }
            return true
        }
        if key == "cycleWindows" {
            if let window { cycle(window, by: seat) }
            return true
        }
        if let tile = Self.tileKeys[key] {
            if let window { self.tile(window, tile) }
            return true
        }
        if let step = Self.spaceKeys[key] {
            toSpace(seat, step)
            return true
        }
        guard key == "restoreWindow" else { return false }
        if let window { restore(window) }
        return true
    }

    // `size` big, its top left where it was as far as its title bar stays in reach; a panel window stood in the bar
    // again; an overlay window's top left where it was.
    public func resize(_ id: Int, _ size: Size) {
        if let panel = panel(id) {
            panel.size = size
            return update()
        }
        if let one = floatingOf(id) {
            one.frame = Rect(x: one.frame.x, y: one.frame.y, size: size)
            machine.place(id, at: one.frame)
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

    // Whether `id` is key for `seat`, or for any seat where nil. An overlay window with the keyboard is the local
    // seat's key window.
    public func isKey(_ id: Int, for seat: String? = Desktop.local) -> Bool {
        let seats = seat.map { [$0] } ?? manager.seatOrder
        return seats.contains { one in
            if let view = showing.of(one) { return view == id }
            return one == Self.local && floatingKey != nil ? floatingKey == id : manager.keyOf(one) == id
        }
    }

    public func state(of id: Int) -> State? {
        if let one = floatingOf(id) {
            let size = one.frame.size
            return State(
                shown: true,
                key: isKey(id, for: nil),
                width: size.width,
                height: size.height,
                titleBar: nil,
                room: nil
            )
        }
        if case let (panel, frame)? = panelsPlaced().first(where: { $0.panel.id == id }) {
            let atEdge = panels.filter { !$0.isView }
            let rooms = Layout.roomsIn(atEdge.map(\.size), width: stage.size.width, bar: bar, controls: controls)
            let room = atEdge.firstIndex { $0.id == id }.map { rooms[$0] }
            let shown = !panel.isView || showing.isShown(id)
            return State(
                shown: shown,
                key: isKey(id, for: nil),
                width: frame.width,
                height: frame.height,
                titleBar: nil,
                room: room
            )
        }
        // A view with no place to stand, its anchor gone or not on screen, shows on no screen.
        if let view = panels.first(where: { $0.id == id && $0.isView }) {
            return State(
                shown: false,
                key: false,
                width: view.size.width,
                height: view.size.height,
                titleBar: nil,
                room: nil
            )
        }
        guard let window = windows[id] else { return nil }
        let frame = manager.frameOf(id)
        return State(
            shown: manager.isShown(id),
            key: isKey(id, for: nil),
            width: frame?.width ?? 0,
            height: frame?.height ?? 0,
            titleBar: Layout.guideOf(window.bar),
            room: nil
        )
    }

    // The normal windows in `seat`'s order, back to front.
    public func windowsNow(_ seat: String = Desktop.local) -> [Seen] {
        manager.orderOf(seat).compactMap { id in
            guard let window = windows[id], let frame = manager.frameOf(id) else { return nil }
            let minimized = manager.isMinimized(seat, id)
            let key = isKey(id, for: seat)
            return Seen(id: id, mod: window.mod, name: window.name, frame: frame, key: key, minimized: minimized)
        }
    }

    // The mod of the normal or overlay window whose content holds `view`, or nil for a view in none.
    public func modOf(_ view: NSView) -> String? {
        let holds = { (page: (any StagePage)?) in page.map { page in view.isDescendant(of: page.view) } ?? false }
        if let window = windows.values.first(where: { window in holds(window.content) }) { return window.mod }

        return floating.first { one in holds(one.content) }?.mod
    }

    // The normal window whose content is `page` or lays it, or nil.
    func windowAt(_ page: any StagePage) -> Int? {
        windows.values.first { window in
            window.content === page
                || children(window.mod).contains { one in one.page === page && one.window == window.id }
        }?.id
    }

    // The normal window or panel window a mod's `page` is laid at, under it, as last laid: its front window on the
    // screen; or nil.
    func frontOf(_ page: AnyObject) -> Int? {
        laidParts.fronts[ObjectIdentifier(page)]
    }

    // The normal window whose frame, buttons or dialogs `page` is, or nil.
    func windowDrawing(_ page: any StagePage) -> Int? {
        windows.values.first { window in
            window.frame === page || window.buttons === page || window.dialog === page
        }?.id
    }

    // The panel windows in the bar, in the order they opened, then the views.
    // The children's views laid, back to front: in the windows, in the panel windows, then in the overlay windows.
    public func childrenNow() -> [Child] {
        laidChildren
    }

    // The overlay windows, back to front, each frame on the machine's screen.
    public func floatingNow() -> [Seen] {
        floating.map { one in
            Seen(id: one.id, mod: one.mod, name: one.name, frame: one.frame, key: isKey(one.id), minimized: false)
        }
    }

    // The overlay windows, back to front, each frame in the desktop's points, from the top left of its stage, where
    // both stages are in windows, or else on the machine's screen.
    public func floatingRead() -> [Seen] {
        floating.map { one in
            let frame = stage.origin.flatMap { desktop in
                one.stage.origin.map { at in
                    Rect(x: at.x - desktop.x, y: at.y - desktop.y, width: one.frame.width, height: one.frame.height)
                }
            }
            return Seen(
                id: one.id,
                mod: one.mod,
                name: one.name,
                frame: frame ?? one.frame,
                key: isKey(one.id),
                minimized: false
            )
        }
    }

    // The mod active at the desktop for `seat`, and the mods that ask for its attention.
    public func active(_ seat: String = Desktop.local) -> String? { activation.activeOf(seat) }
    public func attention(_ seat: String = Desktop.local) -> [String] { activation.attentionOf(seat) }
    // The mods that were active at the desktop, each once, the one last active first.
    public var fronts: [String] { activation.frontsOf(Self.local) }
    // The mods with a normal window open, each once, in the order the first of their windows open opened.
    public var modsOpen: [String] {
        var seen: Set<String> = []
        return windows.keys.sorted().compactMap { id in
            let mod = windows[id]!.mod
            return seen.insert(mod).inserted ? mod : nil
        }
    }

    public func mayActivate(_ mod: String) -> Bool {
        activation.mayActivate(Self.local, mod)
    }

    // Each window of `mod` brought in front as orderFront brings one: its normal windows in the order they stand, back
    // to front, minimized ones too, then its overlay windows. False where it has none open.
    public func forward(_ mod: String) -> Bool {
        let normal = manager.orderOf(Self.local, every: true).filter { id in windows[id]?.mod == mod }
        let ids = normal + floating.filter { one in one.mod == mod }.map(\.id)
        for id in ids { orderFront(id) }
        return !ids.isEmpty
    }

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

    // `seat` sits at the desktop, in the space the local seat is in, with no window key for it, its user named `name`;
    // and leaves it.
    // The local seat stays.
    public func sit(_ seat: String, name: String) {
        names[seat] = name
        guard manager.spaceOfSeat(seat) == nil else { return }
        readSpaces()
        manager.addSeat(seat, space: manager.spaceOfSeat(Self.local) ?? spaces.first)
        activation.addSeat(seat)
        showing.addSeat(seat)
        colours.take(seat)
        update()
    }

    public func leave(_ seat: String) {
        guard seat != Self.local, manager.spaceOfSeat(seat) != nil else { return }
        manager.removeSeat(seat)
        activation.removeSeat(seat)
        showing.removeSeat(seat)
        colours.give(seat)
        names[seat] = nil
        hands[seat] = nil
        if followed == seat { followed = nil }
        update()
    }

    // Who sits, in the order they sat: each seat's id, the name of the colour it is told apart by, and whether the
    // host window shows its view.
    public var seated: [(id: String, colour: String, following: Bool)] {
        manager.seatOrder.map { seat in (seat, colours.of(seat) ?? "", seat == followed) }
    }

    // The host window shows the view of `seat`, the local seat following it, or the local seat's own again with nil
    // or the local seat: answers whether it shows that seat's now. The view changes at once.
    public func follow(_ seat: String?) -> Bool {
        let next = seat.flatMap { seat in seat != Self.local && isSeated(seat) ? seat : nil }
        if next != followed {
            followed = next
            if next != nil { _ = showing.putAway(Self.local) }
            atOnce = true
            update()
            atOnce = false
        }
        return seat != nil && followed == seat
    }

    // A key of the machine's, down or let go: a key down while the local seat follows another ends the following,
    // and until a key is let go what a key would do is not done. Answers whether it is so now.
    public func unfollowed(down: Bool) -> Bool {
        if !down, ending {
            ending = false
            update()
        } else if down, followed != nil {
            ending = true
            _ = follow(nil)
        }
        return ending
    }

    // `seat`'s press on window `id` at `point`: in front for it, and key for it alone.
    func pressed(by seat: String, _ id: Int, at point: Point? = nil) {
        guard let window = windows[id], !manager.isMinimized(seat, id) else { return }
        activation.input(seat, window.mod)
        manager.orderFront(by: seat, id)
        _ = showing.pressed(seat, spared: underAnchorAt(point))
        update()
    }

    // `seat`'s press on the panel window whose content is `page`, at `point` on the stage and `inside` in the
    // content: its input reached the panel's mod, the local seat's takes the keyboard from an overlay window, which
    // resigns key, unless it lies on the overlay's own anchor, and the seat's key window stays. Answers the panel's id,
    // or nil for a page of no panel window.
    func pressed(
        by seat: String,
        panelOf page: any StagePage,
        at point: Point? = nil,
        inside: Point? = nil
    ) -> Int? {
        guard let panel = panels.first(where: { panel in panel.content === page }) else { return nil }
        activation.input(seat, panel.mod)
        if seat == Self.local { takeFromOverlay(pressing: panel.id, at: inside) }
        _ = showing.pressed(seat, spared: [panel.id] + underAnchorAt(point))
        update()
        return panel.id
    }

    // The machine's press `event` on `view`: the local seat's press in the panel window whose content holds `view`
    // (pressPanel), at the point of `event` in that content from its top left. Answers the panel's id, or nil where
    // no panel window's content holds it.
    @discardableResult
    public func pressed(_ event: NSEvent, on view: NSView) -> Int? {
        let holds = { (panel: Panel) in panel.content.map { content in view.isDescendant(of: content.view) } == true }
        guard let panel = panels.first(where: holds), let content = panel.content?.view else { return nil }
        let local = content.convert(event.locationInWindow, from: nil)
        pressPanel(
            panel.id,
            at: Point(x: local.x, y: content.isFlipped ? local.y : content.bounds.height - local.y)
        )
        return panel.id
    }

    // The local seat's keyboard taken from the overlay window that has it, which resigns key as the desktop updates,
    // unless the press at `point` in panel `id`'s content lies on an anchor the panel told for the overlay's mod: the
    // overlay is that mod's own to put away, as its item's command does.
    func takeFromOverlay(pressing id: Int, at point: Point?) {
        let overlay = floatingKey.flatMap { key in floatingOf(key)?.mod }
        let own = point.map { point in
            (anchors[id] ?? []).contains { anchor in anchor.mod == overlay && anchor.rect.contains(point) }
        }
        if own != true { floatingKey = nil }
    }

    // `seat`'s press on the desktop where no window lies: its input reached no mod, and the local seat's takes the
    // keyboard from an overlay window, which resigns key.
    func pressedDesktop(by seat: String, at point: Point? = nil) {
        activation.input(seat, nil)
        if seat == Self.local { floatingKey = nil }
        _ = showing.pressed(seat, spared: underAnchorAt(point))
        update()
    }

    // The layers laid as `seat` sees them, back to front: the windows in its order, each where it rests, those it
    // minimized left out. What the local seat's screen draws is left as it runs.
    func layers(of seat: String) -> [Stage.Layer] {
        guard seat != Self.local else { return laidLayers }
        let windows = manager.viewOf(seat).flatMap { one in
            self.windows[one.id].map { window in rested(window, at: one.frame) } ?? []
        }
        let views = panelsStanding(seat).flatMap { panel, _ in laidParts.panels[panel.id] ?? [] }
        return overlay.withOverlays(laidParts.under + windows + laidParts.over + views, spreads: laidParts.spreads)
    }

    // The layers of `window` where it rests at `frame`, the children its regions show laid over it.
    private func rested(_ window: Window, at frame: Rect) -> [Stage.Layer] {
        let rest = Drawing<Int>.Drawn(id: window.id, frame: frame, opacity: 1, scale: nil, leaving: false)
        let content = Layout.contentOf(frame, bar: window.bar)
        let children = childrenOf(window.mod, window.id, content: content).map { child -> Stage.Layer in
            .page(child.page, rect: child.rect, clip: StageModel.Clip(rect: frame), input: nil)
        }
        return layered(window, as: rest, children: children)
    }

    // The layers laid of the window `id` alone, whatever is over it and whichever seat's order it is in: its frame and
    // buttons, its content, the children its regions show, and their overlays.
    func layers(ofWindow id: Int) -> [Stage.Layer] {
        overlay.withOverlays(laidParts.windows[id] ?? [], spreads: laidParts.spreads)
    }

    // Whether `seat` sits at the desktop.
    func isSeated(_ seat: String) -> Bool {
        manager.spaceOfSeat(seat) != nil
    }

    // The key window of `seat` and its content, or nil where it has none.
    func keyContent(_ seat: String) -> (window: Int, page: any StagePage)? {
        if let id = showing.of(seat), let page = panel(id)?.content { return (id, page) }
        guard let id = manager.keyOf(seat), let page = windows[id]?.content else { return nil }
        return (id, page)
    }

    // The cursors the stage draws while seats are told apart (Marks.apart): of each seat but the one whose view the
    // host window shows, once its pointer is somewhere, in the order they sat, covered as Marks.cursorOn says of what
    // stands on its screen and on the one the host window shows.
    var cursors: [SeatCursor] {
        guard Marks.apart(manager.seatOrder.count) else { return [] }
        let shown = followed ?? Self.local
        let seats = manager.spaceOfSeat(shown).map(manager.seatsIn) ?? []
        let viewed = stackOf(shown)
        return seats.compactMap { seat in
            guard seat != shown, let hand = hands[seat], let point = hand.pointer else { return nil }
            let cursor = Marks.cursorOn(point, stackOf(seat), viewed)
            let named = Marks.nameLeft(hand.acted, clock.now) > 0
            return SeatCursor(id: seat, name: names[seat] ?? seat, colour: colours.of(seat) ?? "", at: point,
                              under: cursor.under, named: named, press: hand.press, glide: Marks.glides(.point))
        }
    }

    // The machine's pointer at `point` on the desktop: the local seat's pointer.
    func machinePointed(_ point: Point) {
        hands[Self.local, default: Hand()].pointer = point
        acted(Self.local)
    }

    // Each window's handles drawn on its frame: one for each seat in the space the host window shows whose pointer is
    // over a reach of the window's frame, or whose press on one holds it, at the pointer or where it pressed.
    func drawHandles() {
        let space = manager.spaceOfSeat(followed ?? Self.local)
        var handles: [Int: [WindowHandle]] = [:]
        for seat in hands.keys.sorted() where manager.spaceOfSeat(seat) == space {
            guard let pointed = pointedOf(seat),
                let window = windows.values.first(where: { $0.frame === pointed.page }),
                let edge = window.frame.reaches.first(where: { $0.rect.contains(pointed.at) })?.edge
            else { continue }
            let point = Point(x: pointed.at.x - Layout.shadow, y: pointed.at.y - Layout.shadow)
            let handle = WindowHandle(seat: seat, colour: colours.of(seat) ?? "", edge: edge, point: point)
            handles[window.id, default: []].append(handle)
        }
        for window in windows.values {
            window.frame.show(handles: handles[window.id] ?? [], reduced: drawing.reduced ?? true)
        }
    }

    // The page `seat`'s pointer is over and the pointer in it, or, while its press holds a page, that page and where
    // it pressed in it.
    private func pointedOf(_ seat: String) -> (page: any StagePage, at: Point)? {
        guard let hand = hands[seat] else { return nil }
        if let down = hand.down {
            return hand.press.map { press in
                (down.page, Point(x: press.x - down.origin.x, y: press.y - down.origin.y))
            }
        }
        return hand.pointer.flatMap { pointer in stage.hit(layers(of: seat), at: pointer) }
    }

    // `seat`'s pointer did something now: its cursor's name shows from then, and its fold is due once.
    func acted(_ seat: String) {
        hands[seat]?.acted = clock.now
        guard folding.insert(seat).inserted else { return }
        clock.after(Marks.name) { [weak self] in self?.foldDue(seat) }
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
    // Laid again, each dialog where its window's content is now, the keyboard given to a new key window, the contents
    // told their state, the host app's window titled where its key window's mod changed, and each listener.
    func update() {
        for (ask, place) in placesOf { _ = dialogs.move(ask, dialogAt(place)) }
        settleViews()
        let key = manager.keyOf(Self.local).flatMap { windows[$0]?.mod }
        let viewOf = { (seat: String) in self.showing.of(seat).flatMap { self.panel($0)?.mod } }
        for seat in manager.seatOrder where seat != Self.local {
            activation.setActive(seat, viewOf(seat) ?? manager.keyOf(seat).flatMap { windows[$0]?.mod })
        }
        let overlay = floatingKey.flatMap { id in floatingOf(id)?.mod }
        activation.setActive(Self.local, viewOf(Self.local) ?? overlay ?? key)
        layout()
        focus()
        tell()
        tellSpaces()
        if key != titled {
            titled = key
            onTitled(key)
        }
        for listener in listeners.values { listener() }
    }

    // The keyboard of the host app's window given to the key window's content, or to its dialogs while one is up; the
    // keyboard of the machine's window of the overlay window that has it given to its content; taken from the view
    // that had it where no window is key.
    private func focus() {
        if let overlay = floatingKey.flatMap(floatingOf) {
            let content = (overlay.content ?? overlay.page)?.view
            guard content !== focused else { return }
            focused = content
            content?.window?.makeFirstResponder(content)
            return
        }
        let window = manager.keyOf(Self.local).flatMap { id in windows[id] }
        let view = showing.of(Self.local).flatMap { id in panel(id)?.content?.view }
        let content = followed != nil || ending ? following : view ?? window.flatMap { key -> NSView? in
            dialogs.inWindow(key.id).isEmpty ? key.content?.view : key.dialog
        }
        guard content !== focused else { return }
        if content == nil, let had = focused, let responder = had.window?.firstResponder as? NSView,
            responder.isDescendant(of: had) {
            had.window?.makeFirstResponder(nil)
        }
        focused = content
        content?.window?.makeFirstResponder(content)
    }

    // Whether `view`, on the stage, may have the keyboard of the host app's window (KeyboardGate).
    private func mayTake(_ view: NSView, _ pressed: NSView?) -> Bool {
        KeyboardGate.mayTake(
            view,
            given: handed ?? focused,
            pressed: pressed,
            parent: { view in view.superview },
            isLaid: isLaid
        )
    }

    // The windows as Drawing draws them, the next frame laid once it is due while a motion runs.
    private func layout() {
        let view = manager.viewOf(followed ?? Self.local).filter { windows[$0.id] != nil }
        let drawn = drawing.drawnNow(view, at: clock.now, held: inHand, atOnce: atOnce)
            .compactMap { one in windows[one.id].map { ($0, one) } }
        let mark = drops.drawnNow(
            dropping.map { tile in [(id: dropShown, frame: Layout.tileOf(tile, area: Layout.tiledIn(area)))] } ?? [],
            at: clock.now,
            atOnce: atOnce
        ).last
        if drawing.running || drops.running { tick() }
        laidChildren = []
        var childPages: Set<ObjectIdentifier> = []
        let laid = { (mod: String, id: Int, name: String?, content: Rect, frame: Rect, radius: Double, origin: Point) in
            self.childrenOf(mod, id, content: content).map { one -> Stage.Layer in
                childPages.insert(ObjectIdentifier(one.page))
                let cut = Self.cut(one.rect, to: frame)
                let seen = Rect(x: origin.x + cut.x, y: origin.y + cut.y, width: cut.width, height: cut.height)
                self.laidChildren.append(Child(mod: one.child, parent: mod, window: name, frame: seen))
                let clip = StageModel.Clip(rect: frame, cornerRadius: radius)
                return .page(one.page, rect: one.rect, clip: clip, input: nil)
            }
        }
        let key = if let followed { manager.keyOf(followed) } else {
            floatingKey == nil ? manager.keyOf(Self.local) : nil
        }
        let each = drawn.map { window, one in
            let content = Layout.contentOf(one.frame, bar: window.bar)
            let origin = Point(x: 0, y: 0)
            let children = one.leaving
                ? []
                : laid(window.mod, window.id, window.name, content, one.frame, Layout.radius, origin)
            return (window.id, framed(window, as: one, key: window.id == key, children: children))
        }
        let windows = each.flatMap { _, layers in layers }
        var placed: [Int: [Stage.Layer]] = [:] // each panel window on some seat's screen, by its id
        for (panel, frame) in panelsStanding() {
            let radius = panel.isView ? Anchored.View.radius : Layout.panelRadius(frame)
            let children = laid(panel.mod, panel.id, panel.name, frame, frame, radius, Point(x: 0, y: 0))
            let clip = StageModel.Clip(rect: frame, cornerRadius: radius)
            placed[panel.id] = [.material(.popover, rect: frame, cornerRadius: radius)]
                + (panel.content.map { [Stage.Layer.page($0, rect: frame, clip: clip)] } ?? []) + children
        }
        let inBar = panelsStanding(Self.local).flatMap { panel, _ in placed[panel.id] ?? [] }
        // The content of each view on other seats' screens alone, laid unseen at the bottom to take their input, and
        // its overlay laid unseen at its spread.
        let local = Set(panelsStanding(Self.local).map(\.panel.id))
        let elsewhere = panelsStanding().filter { !local.contains($0.panel.id) }.compactMap { panel, frame in
            panel.content.map { Stage.Layer.page($0, rect: frame, input: [], opacity: 0) }
        }
        // The page of an overlay window's mod is laid in the first of them where the mod has no other window and no
        // other stage shows it as a child's view.
        let over = floating.map { one in
            let full = Rect(x: 0, y: 0, size: one.frame.size)
            let held = one.page.flatMap { page in
                holderOf(page) === one && !childPages.contains(ObjectIdentifier(page)) ? page : nil
            }
            let children = laid(one.mod, one.id, one.name, full, full, 0, Point(x: one.frame.x, y: one.frame.y))
            return (one, (held.map { [Stage.Layer.page($0, rect: full, input: [])] } ?? [])
                + (one.content.map { [Stage.Layer.page($0, rect: full)] } ?? []) + children)
        }
        var fronts: [ObjectIdentifier: (page: any StagePage, frame: Rect, window: Int)] = [:]
        var pages: [ObjectIdentifier] = []
        for (window, one) in drawn where !one.leaving {
            guard let page = window.page, !childPages.contains(ObjectIdentifier(page)) else { continue }
            let key = ObjectIdentifier(page)
            if fronts[key] == nil { pages.append(key) }
            fronts[key] = (page, one.frame, window.id)
        }
        // The pages whose front window is a panel window, and each panel's content, over the stage.
        var spreads: [ObjectIdentifier: Rect] = [:]
        for (panel, frame) in panelsStanding() {
            if let content = panel.content { spreads[ObjectIdentifier(content)] = Rect(x: 0, y: 0, size: stage.size) }
            guard let page = panel.page, fronts[ObjectIdentifier(page)] == nil,
                !childPages.contains(ObjectIdentifier(page))
            else { continue }
            let key = ObjectIdentifier(page)
            pages.append(key)
            fronts[key] = (page, frame, panel.id)
            spreads[key] = Rect(x: 0, y: 0, size: stage.size)
        }
        let under = pages.compactMap { fronts[$0] }.map { Stage.Layer.page($0.page, rect: $0.frame, input: []) }
        let marked = mark.map { one in
            [Stage.Layer.page(dropMark, rect: one.frame, input: [], opacity: one.opacity, scale: Self.scale(one.scale))]
        } ?? []
        laidParts = Laid(under: under, windows: Dictionary(each) { one, _ in one }, over: marked, panels: placed,
                         spreads: spreads, fronts: fronts.mapValues(\.window))
        let full = Rect(x: 0, y: 0, size: stage.size)
        let cursors = Marks.apart(manager.seatOrder.count)
            ? [Stage.Layer.page(seatCursors, rect: full, input: [])] : []
        let shows = followed != nil || ending
        let followingLaid = shows ? [Stage.Layer.page(following, rect: full, input: followed == nil ? [] : nil)] : []
        following.shown = followed.map { seat in
            Following.Shown(name: names[seat] ?? seat, colour: colours.of(seat) ?? "", bar: bar)
        }
        laidLayers = overlay.withOverlays(elsewhere + under + windows + marked + inBar, spreads: spreads) + cursors
            + followingLaid
        seatCursors.cursors = self.cursors
        stage.lay(laidLayers)
        drawHandles()
        for (one, layers) in over {
            one.laid = layers
            one.stage.lay(overlay.withOverlays(layers))
        }
        onChildren(childPages)
    }

    // The children the regions of window `id` of `mod` show, each at its rect from `content`.
    private func childrenOf(_ mod: String, _ id: Int, content: Rect)
        -> [(child: String, page: any StagePage, rect: Rect)] {
        children(mod).filter { one in one.window == id }.map { one in
            let rect = Rect(x: content.x + one.rect.x, y: content.y + one.rect.y, width: one.rect.width,
                            height: one.rect.height).rounded()
            return (one.child, one.page, rect)
        }
    }

    // `rect` cut to `frame`.
    private static func cut(_ rect: Rect, to frame: Rect) -> Rect {
        let (x, y) = (max(rect.x, frame.x), max(rect.y, frame.y))
        let width = max(0, min(rect.x + rect.width, frame.x + frame.width) - x)
        return Rect(x: x, y: y, width: width, height: max(0, min(rect.y + rect.height, frame.y + frame.height) - y))
    }

    // The fold of the name of `seat`'s cursor is due: it waits on what the pointer did since, and the cursors are
    // drawn again once the name shows no longer.
    private func foldDue(_ seat: String) {
        let left = Marks.nameLeft(hands[seat]?.acted, clock.now)
        guard left <= 0 else { return clock.after(left) { [weak self] in self?.foldDue(seat) } }
        folding.remove(seat)
        seatCursors.cursors = cursors
    }

    // What stands on the screen of `seat`, from the back: its windows in its order, the band of the host's bar, then
    // the panel windows.
    private func stackOf(_ seat: String) -> [Marks.Stand<Int>] {
        let band = Marks.Stand(id: -1, frame: Rect(x: 0, y: 0, width: stage.size.width, height: bar))
        return manager.viewOf(seat).map { one in Marks.Stand(id: one.id, frame: one.frame, radius: Layout.radius) }
            + [band]
            + panelsStanding(seat).map { panel, frame in
                let radius = panel.isView ? Anchored.View.radius : Layout.panelRadius(frame)
                return Marks.Stand(id: panel.id, frame: frame, radius: radius)
            }
    }

    // Every panel window at its frame, the views that stand whether shown or not.
    func panelsPlaced() -> [(panel: Panel, frame: Rect)] {
        let (edged, opened) = openedNow()
        let frames = panels.contains(where: \.isView) ? Anchored.standingOf(bounds, opened).frames : [:]
        return panels.compactMap { panel in edged[panel.id].map { (panel, $0) } }
            + panels.compactMap { panel in frames[panel.id].map { (panel, $0) } }
    }

    func panel(_ id: Int) -> Panel? {
        panels.first { $0.id == id }
    }

    private func floatingOf(_ id: Int) -> Floating? {
        floating.first { $0.id == id }
    }

    // The overlay window whose content or page is `page`, or nil.
    func floatingAt(_ page: any StagePage) -> Int? {
        floating.first { one in one.content === page || one.page === page }?.id
    }

    // The normal or overlay window whose content holds `view`, or nil.
    private func holderOf(_ view: NSView) -> Int? {
        if let window = windows.values.first(where: { window in holds(window.content, view) }) { return window.id }
        return floating.first { one in holds(one.content, view) || holds(one.page, view) }?.id
    }

    // The seat whose press is held in the page holding `view`, the local one where none is.
    private func seatPressing(_ view: NSView) -> String {
        hands.first { _, hand in hand.down.map { down in holds(down.page, view) } ?? false }?.key ?? Self.local
    }

    // Whether `view` is in `page` or in the overlay over it, a document of its own beside the page.
    private func holds(_ page: (any StagePage)?, _ view: NSView) -> Bool {
        guard let page else { return false }
        if view.isDescendant(of: page.view) { return true }

        return overlay.surfaceOver(page).map { surface in view.isDescendant(of: surface.view) } ?? false
    }

    // A drag of overlay window `id` `by` from the press, which moves it, the frame it is left at kept. Answers whether
    // `id` is an overlay window.
    private func moved(floating id: Int, _ phase: Phase, by: Point) -> Bool {
        guard let one = floatingOf(id) else { return false }
        if phase == .began { movingFloating = (id, one.frame) }
        guard let from = movingFloating, from.id == id, phase != .began else { return true }
        one.frame = Rect(x: from.from.x + by.x, y: from.from.y + by.y, size: from.from.size)
        machine.place(id, at: one.frame)
        guard phase == .ended else { return true }
        movingFloating = nil
        if let name = one.name { keep(one.frame, of: one.mod, name, level: Self.floatingLevel) }
        return true
    }

    // The page the floating window `id` shows and the window's frame, or nil.
    // The overlay window that holds `page`: none while a normal or panel window has it, else the first opened.
    private func holderOf(_ page: any StagePage) -> Floating? {
        let other = windows.values.contains { $0.page === page } || panels.contains { $0.page === page }
        return other ? nil : floating.filter { $0.page === page }.min { $0.id < $1.id }
    }

    // What overlay window `id`'s stage lays under the overlays.
    func floatingLaid(_ id: Int) -> [Stage.Layer] {
        floatingOf(id)?.laid ?? []
    }

    func floatingPage(_ id: Int) -> (page: any StagePage, frame: Rect)? {
        floatingOf(id).flatMap { one in one.content.map { page in (page, one.frame) } }
    }

    // A window as it is drawn (layered): its frame ringed in the colour of each seat whose key window it is while
    // seats are told apart (Marks.apart), its buttons, and its dialogs.
    private func framed(_ window: Window, as drawn: Drawing<Int>.Drawn, key: Bool, children: [Stage.Layer])
        -> [Stage.Layer] {
        let rings = Marks.apart(manager.seatOrder.count)
            ? manager.seatsOf(window.id).compactMap { colours.of($0) } : []
        window.frame.draw(frame: drawn.frame, title: window.title, key: key, rings: rings, look: look)
        window.buttons.draw(key: key)
        window.dialog.dialogs = dialogs.inWindow(window.id)
        return layered(window, as: drawn, children: children)
    }

    // The layers of a window drawn as `drawn`: its frame, taking a press on the window and on the reaches that resize
    // it, its content, the children's views laid over it, and its buttons and dialogs over them, all at its opacity
    // and scale; one leaving takes no press.
    private func layered(_ window: Window, as drawn: Drawing<Int>.Drawn, children: [Stage.Layer]) -> [Stage.Layer] {
        let frame = drawn.frame
        let parts = Layout.partsOf(frame)
        let reaches = window.bar.enabled[.zoom] == true ? parts.edges.map(\.rect) : []
        let room = WindowButtons.roomOf(window.bar)
        let (opacity, scale) = (drawn.opacity, Self.scale(drawn.scale))
        let input = { (rects: [Rect]?) in drawn.leaving ? [] : rects }
        let clip = StageModel.Clip(rect: frame, cornerRadius: Layout.radius)
        let content = window.content.map { page in
            let rect = Layout.contentOf(frame, bar: window.bar)
            return Stage.Layer.page(page, rect: rect, clip: clip, input: input(nil), opacity: opacity, scale: scale)
        }
        let buttons = Rect(x: frame.x, y: frame.y, size: room.size)
        let edges = input([parts.window] + reaches)
        let up = dialogs.inWindow(window.id)
        let dialog = up.isEmpty
            ? nil
            : Stage.Layer.page(
                window.dialog,
                rect: frame,
                clip: clip,
                input: input(up.map(\.rect)),
                opacity: opacity,
                scale: scale
            )
        let laid: [Stage.Layer?] = [
            .page(window.frame, rect: parts.rect, input: edges, opacity: opacity, scale: scale),
            content
        ]
        let over: [Stage.Layer?] = [
            .page(window.buttons, rect: buttons, clip: clip, input: input(room.input), opacity: opacity, scale: scale),
            dialog
        ]
        return laid.compactMap { $0 } + children + over.compactMap { $0 }
    }

    // Where a dialog of a page `place` places stands: over its window's content, or its rect there, from the window's
    // top left.
    private func dialogAt(_ place: DialogPlace) -> Dialog<Int, Int>.At? {
        guard let placed = place(), let window = windows[placed.id], let frame = manager.frameOf(placed.id) else {
            return nil
        }
        let content = Layout.contentOf(Rect(x: 0, y: 0, size: frame.size), bar: window.bar)
        return Dialog<Int, Int>.At(window: window.id, content: content, rect: placed.rect)
    }

    // A key pressed to the dialogs of window `id`, on the one asked last: Return and Escape answer it, and in a prompt
    // text and Backspace edit its text.
    private func keyDialog(_ id: Int, key: String?, text: String?) {
        guard let dialog = dialogs.inWindow(id).last else { return }
        if let text {
            _ = dialogs.type(dialog.ask, dialog.value + text)
        } else if key == "Backspace" {
            _ = dialogs.type(dialog.ask, String(dialog.value.dropLast()))
        } else if let part = key.flatMap({ Dialog<Int, Int>.keyed(dialog.kind, $0) }) {
            answer(dialog, part)
        }
        update()
    }

    // A press on the dialogs of window `id` from `from` to `to`, each from its top left: on the one asked last that
    // stands where it went down, answered as the part it went down on says, where it is let go on that part.
    private func pressDialog(_ id: Int, from: Point, to: Point) {
        let holds = { (rect: Rect) in
            from.x >= rect.x && from.y >= rect.y && from.x < rect.x + rect.width && from.y < rect.y + rect.height
        }
        guard let dialog = dialogs.inWindow(id).last(where: { holds($0.rect) }) else { return }
        let part = dialog.partAt(from)
        guard dialog.partAt(to) == part else { return }
        answer(dialog, part)
    }

    private func answer(_ dialog: Dialog<Int, Int>, _ part: String) {
        guard let answer = Dialog<Int, Int>.answerOf(dialog.kind, value: dialog.value, part) else { return }
        onDialogAnswer(dialog.ask, answer)
    }

    private static func scale(_ scale: Motion.Scale?) -> StageModel.Scale? {
        scale.map { StageModel.Scale(by: $0.by, x: $0.x, y: $0.y) }
    }

    // The tile the window the hand moves takes let go now, or none, its mark shown anew as it comes from none.
    private func drop(_ tile: Layout.Tile?) {
        if dropping == nil, tile != nil {
            drops.forget(dropShown)
            dropShown += 1
        }
        dropping = tile
    }

    // The drag of the window the hand moves ends, its mark going.
    private func endMove() {
        if let id = moving?.id { inHand.remove(id) }
        moving = nil
        drop(nil)
    }

    // The next frame of the windows' motion laid once it is due.
    private func tick() {
        guard !ticking else { return }
        ticking = true
        clock.later { [weak self] in
            guard let self else { return }
            ticking = false
            layout()
        }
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
        for one in floating where one.content != nil {
            guard let state = state(of: one.id), state != one.told else { continue }
            let resigns = one.told?.key == true && !state.key
            one.told = state
            if resigns { told.insert((one.id, state), at: 0) } else { told.append((one.id, state)) }
        }
        for (id, state) in told { onState(id, state) }
    }

    // The frame the window was left at, by its mod and its name: zoomed, the one zoom left.
    private func remember(_ id: Int) {
        guard let window = windows[id], let name = window.name, let frame = manager.standardFrameOf(id) else { return }
        keep(frame, of: window.mod, name, level: Self.level)
    }

    // The frame the window `name` of `mod` was left at, at `level`.
    private func keep(_ frame: Rect, of mod: String, _ name: String, level: String) {
        var mods = Self.members(kept())
        var names = Self.members(mods[JSONName(mod)] ?? .null)
        names[JSONName(name)] = .object([
            "level": .string(level),
            "x": .number(frame.x),
            "y": .number(frame.y),
            "width": .number(frame.width),
            "height": .number(frame.height)
        ])
        mods[JSONName(mod)] = .object(names)
        let next = JSONValue.object(mods)
        frames = next
        Task { [state] in try? await state.write(Self.framesKey, next) }
    }

    // The frame the window `name` of `mod` was left at, where it was left at `level`.
    private func leftAt(_ mod: String, _ name: String, level: String = Desktop.level) -> Rect? {
        guard let left = kept()[mod]?[name], left["level"]?.string == level,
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

    // In the tile `tile` of the tile area, where the window is resizable: the frame it had before is kept for its
    // return.
    private func tile(_ window: Window, _ tile: Layout.Tile) {
        guard window.bar.enabled[.zoom] == true else { return }
        manager.tile(by: Self.local, window.id, tile, frame: Layout.tileOf(tile, area: Layout.tiledIn(area)))
        update()
    }

    // The back-most of the windows of `window`'s mod on `seat`'s screen comes in front for it, where it has two or
    // more.
    private func cycle(_ window: Window, by seat: String) {
        let ids = manager.orderOf(seat).filter { id in
            windows[id]?.mod == window.mod && !manager.isMinimized(seat, id)
        }
        guard ids.count > 1 else { return }
        guard seat != Self.local else { return orderFront(ids[0]) }
        manager.orderFront(by: seat, ids[0])
        update()
    }

    // Out of its tile, back at the frame it had before it took one.
    private func restore(_ window: Window) {
        guard manager.tileNameOf(window.id) != nil else { return }
        manager.untile(by: Self.local, window.id)
        update()
    }

    // The windows kept where their title bar can be reached on the desktop as it changes size.
    private func resized() {
        let area = area
        manager.retake(area: Layout.tiledIn(area)) { id, frame in
            Layout.kept(frame, desktop: area, bar: windows[id]?.bar.height ?? Layout.titleBarHeight)
        }
        atOnce = true
        update()
        atOnce = false
    }
}

// The hand of `seat`, the person's where it is not told, on a normal window, as the frame takes it and as a driver
// gives it: none on a window the seat minimized or gone. Each reaches the window's mod as the seat's input and brings
// the window in front as the seat's key window first.
extension Desktop: FrameHand {
    // The machine's pointer at `point` from the top left of the window's frame.
    func machinePointed(_ id: Int, at point: Point) {
        guard let frame = manager.frameOf(id) else { return }
        machinePointed(Point(x: frame.x + point.x, y: frame.y + point.y))
    }

    // A press in the window.
    public func press(_ id: Int, by seat: String = Desktop.local) {
        if seat == Self.local, byHand(floating: id, { _ in }) { return }
        byHand(id, by: seat) { _ in }
    }

    // A click of the button `button` of its title bar: a press in the window, then the button acts where it is
    // enabled; close asks the window's owner to close it.
    public func click(_ id: Int, _ button: Layout.Button, by seat: String = Desktop.local) {
        byHand(id, by: seat) { _ in }
        byHand(id, by: seat) { window in clicked(window, button, by: seat) }
    }

    // A drag of its title bar by `by`, let go, or of an overlay window, which moves by `by`, the frame it is left at
    // kept.
    public func move(_ id: Int, by: Point, seat: String = Desktop.local) {
        let moved = seat == Self.local && byHand(floating: id) { one in
            one.frame = Rect(x: one.frame.x + by.x, y: one.frame.y + by.y, size: one.frame.size)
            machine.place(id, at: one.frame)
            if let name = one.name { keep(one.frame, of: one.mod, name, level: Self.floatingLevel) }
        }
        if moved { return }
        move(id, .began, by: Point(x: 0, y: 0), seat: seat)
        move(id, .ended, by: by, seat: seat)
    }

    // A drag of its title bar, or of its content's drag regions pressed at `pressed` in the content, the middle of its
    // title bar where it is not told, `by` from the press: it begins as a press in the window, and the window follows,
    // its edges landing on those they come within Layout.snap of, under the host's bar. A tiled one leaves its tile as
    // it starts to move, at the frame it had, the pointer held where it grabbed it across the title bar. Let go with
    // the pointer at a side of the tile area, a resizable window takes the tile there, which DropMark shows over the
    // windows while the pointer is there; otherwise it is left where its title bar can be reached.
    public func move(_ id: Int, _ phase: Phase, by: Point, pressed: Point? = nil, seat: String = Desktop.local) {
        if moved(floating: id, phase, by: by) { return }
        guard let window = windows[id], !manager.isMinimized(seat, id), let from = manager.frameOf(id) else {
            return
        }
        if phase == .began {
            let inset = window.bar.style == .titled ? window.bar.height : 0
            let grab = pressed.map { Point(x: $0.x, y: $0.y + inset) }
                ?? Point(x: (from.width / 2).rounded(), y: (window.bar.height / 2).rounded())
            moving = (id, from, grab)
            return press(id, by: seat)
        }
        guard var held = moving, held.id == id else { return }
        if by != Point(x: 0, y: 0), manager.tileNameOf(id) != nil, let before = manager.standardFrameOf(id) {
            let across = (held.grab.x * before.width / held.from.width).rounded()
            let left = held.from.x + held.grab.x - across
            held.from = Rect(x: left, y: held.from.y, width: before.width, height: before.height)
            held.grab.x = across
            moving = held
            manager.untile(by: seat, id, frame: held.from)
        }
        let tileArea = Layout.tiledIn(area)
        let goes = Rect(x: held.from.x + by.x, y: held.from.y + by.y, width: held.from.width, height: held.from.height)
        let sides: Set<Layout.Side> = [.top, .bottom, .left, .right]
        let snapped = Layout.snapped(goes, sides: sides, others: others(id), area: tileArea)
        let frame = Layout.underBar(snapped, desktop: area, moved: true)
        let pointer = Point(x: held.from.x + held.grab.x + by.x, y: held.from.y + held.grab.y + by.y)
        let tile = window.bar.enabled[.zoom] == true ? Layout.dropAt(pointer, area: tileArea) : nil
        defer { update() }
        guard phase == .ended else {
            inHand.insert(id)
            drop(tile)
            return manager.setFrame(by: seat, id, frame)
        }
        endMove()
        if let tile {
            manager.tile(by: seat, id, tile, frame: Layout.tileOf(tile, area: tileArea))
        } else {
            manager.setFrame(by: seat, id, Layout.kept(frame, desktop: area, bar: window.bar.height))
        }
        remember(id)
    }

    // A drag of its edge or corner `edge` by `by` from `from`, the frame it had as it was pressed, its own where nil,
    // the window following as it is dragged (`changed`) and as it is let go (`ended`): the sides it moves land on the
    // edges they come within Layout.snap of, under the host's bar, never below the window's minimum, the window kept
    // where its title bar can be reached. A window that is not resizable takes none.
    public func resize(
        _ id: Int,
        edge: Layout.Edge,
        from: Rect? = nil,
        by: Point,
        phase: Phase = .ended,
        seat: String = Desktop.local
    ) {
        inHand.insert(id)
        defer { if phase == .ended { inHand.remove(id) } }
        byHand(id, by: seat) { window in
            guard window.bar.enabled[.zoom] == true, let from = from ?? manager.frameOf(id) else { return }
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
            manager.setFrame(by: seat, id, Layout.kept(frame, desktop: area, bar: window.bar.height))
            if phase == .ended { remember(id) }
        }
    }

    // A drag of the drag regions of the content holding `view`, a normal or overlay window's, pressed at `pressed` in
    // the view, `by` from the press, by the seat whose press is held in it, the local one where none is.
    public func move(holding view: NSView, _ phase: Phase, by: Point, pressed: Point? = nil) {
        guard let id = holderOf(view) else { return }
        move(id, phase, by: by, pressed: pressed, seat: seatPressing(view))
    }

    // A double click on the drag regions of the content holding `view`: its title bar's, for a normal window.
    public func doubleClick(holding view: NSView) {
        guard let id = holderOf(view), windows[id] != nil else { return }
        doubleClick(id, by: seatPressing(view))
    }

    // A double click on its title bar does what the person set it to, where the window's button for it acts.
    public func doubleClick(_ id: Int, by seat: String = Desktop.local) {
        byHand(id, by: seat) { window in
            guard let action = actionOnDoubleClick(), action != .close else { return }
            clicked(window, action, by: seat)
        }
    }

    private func byHand(_ id: Int, by seat: String = Desktop.local, _ handler: (Window) -> Void) {
        guard let window = windows[id], !manager.isMinimized(seat, id) else { return }
        activation.input(seat, window.mod)
        if seat == Self.local { floatingKey = nil }
        manager.orderFront(by: seat, id)
        _ = showing.pressed(seat)
        handler(window)
        update()
    }

    // An overlay window takes the person's press and drag alone: in front, it has the keyboard first. Answers whether
    // `id` is an overlay window.
    private func byHand(floating id: Int, _ handler: (Floating) -> Void) -> Bool {
        guard let one = floatingOf(id) else { return false }
        activation.input(Self.local, one.mod)
        floating.removeAll { $0 === one }
        floating.append(one)
        floatingKey = id
        handler(one)
        update()
        return true
    }

    private func clicked(_ window: Window, _ button: Layout.Button, by seat: String = Desktop.local) {
        guard window.bar.enabled[button] == true else { return }
        switch button {
        case .close: onCloseAsked(window.id)
        case .minimize: manager.minimize(by: seat, window.id)
        case .zoom:
            manager.zoom(by: seat, window.id, area: Layout.tiledIn(area))
            remember(window.id)
        }
    }

    // The frames of the other windows on the desktop.
    private func others(_ id: Int) -> [Rect] {
        manager.viewOf(Self.local).filter { $0.id != id }.map(\.frame)
    }
}
