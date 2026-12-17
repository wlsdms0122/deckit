//
//  CornerPictureTests.swift
//  DeckitShellTests
//
//  Created by JSilver on 12/17/26.
//

import Testing
import AppKit
import Deck
import DeckitSystem
@testable import DeckitShell

// The desktop's layers laid on a real stage in a host window off screen, never ordered front, with stand-in pages that
// draw one colour, and the stage's picture read by a rounded corner at the pixels the corner's radius picks: the one
// just outside it shows what is behind the window, the one just inside the window's own.
@Suite("Corner picture")
@MainActor
struct CornerPictureTests {
    // A page that draws one colour over its bounds, rounded by `radius`, clear outside the rounding.
    final class Painted: StagePage {
        // MARK: - Property
        let view = NSView()
        var inputRegion: [CGRect]?
        var isClosed = false
        private let colour: Pixel
        private let radius: Double

        // MARK: - Initializer
        init(_ colour: Pixel, radius: Double = 0) {
            self.colour = colour
            self.radius = radius
        }

        // MARK: - Public
        func picture() async -> CGImage? {
            let width = Int(view.bounds.width)
            let height = Int(view.bounds.height)
            guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: nil,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return nil }

            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setFillColor(colour.cg)
            context.fillPath()
            return context.makeImage()
        }
    }

    // A pixel's red, green, blue and alpha, 0 to 255.
    struct Pixel: Equatable, CustomStringConvertible {
        // MARK: - Property
        static let behind = Pixel(red: 0, green: 0, blue: 255, alpha: 255)
        static let content = Pixel(red: 255, green: 0, blue: 0, alpha: 255)
        static let overlay = Pixel(red: 0, green: 255, blue: 0, alpha: 255)
        static let clear = Pixel(red: 0, green: 0, blue: 0, alpha: 0)

        let red: Int
        let green: Int
        let blue: Int
        let alpha: Int

        var cg: CGColor {
            CGColor(
                srgbRed: CGFloat(red) / 255,
                green: CGFloat(green) / 255,
                blue: CGFloat(blue) / 255,
                alpha: CGFloat(alpha) / 255
            )
        }

        var description: String {
            "rgba(\(red), \(green), \(blue), \(alpha))"
        }

        // MARK: - Public
        // Whether this is `under` as a shadow over it leaves it: as opaque, no channel brighter.
        func shades(_ under: Pixel) -> Bool {
            alpha == under.alpha
                && zip([red, green, blue], [under.red, under.green, under.blue]).allSatisfy { $0 <= $1 }
        }
    }

    // The pixel just outside a rounded corner of a frame and the one just inside it, on its diagonal.
    struct Corner {
        // MARK: - Property
        let outside: Point
        let inside: Point

        // MARK: - Public
        // The top left, top right, bottom left and bottom right corners of `frame` rounded by `radius`: a pixel
        // whose nearest point is a point past the rounding, and one whose farthest point is a point short of it.
        static func of(_ frame: Rect, radius: Double) -> [Corner] {
            let cut = radius - radius / 2.squareRoot()
            let out = (cut - 1.5).rounded(.down)
            let into = (cut + 1.5).rounded(.down)
            let right = frame.x + frame.width - 1
            let bottom = frame.y + frame.height - 1
            return [
                Corner(at: frame.x, frame.y, by: out, into: into, toward: 1, 1),
                Corner(at: right, frame.y, by: out, into: into, toward: -1, 1),
                Corner(at: frame.x, bottom, by: out, into: into, toward: 1, -1),
                Corner(at: right, bottom, by: out, into: into, toward: -1, -1)
            ]
        }

        // MARK: - Private
        // The pixels `out` and `into` from the corner pixel at `x`, `y`, toward the frame's middle by `across`, `down`.
        private init(at x: Double, _ y: Double, by out: Double, into: Double, toward across: Double, _ down: Double) {
            outside = Point(x: x + across * out, y: y + down * out)
            inside = Point(x: x + across * into, y: y + down * into)
        }
    }

    // A PNG's pixels, read from its top left.
    struct Picture {
        // MARK: - Property
        private let drawn: NSBitmapImageRep

        // MARK: - Initializer
        init?(_ png: Data) {
            guard let drawn = NSBitmapImageRep(data: png), drawn.bitsPerSample == 8, drawn.samplesPerPixel == 4 else {
                return nil
            }
            self.drawn = drawn
        }

        // MARK: - Public
        func at(_ point: Point) -> Pixel {
            var samples = [Int](repeating: 0, count: 4)
            drawn.getPixel(&samples, atX: Int(point.x), y: Int(point.y))
            return Pixel(red: samples[0], green: samples[1], blue: samples[2], alpha: samples[3])
        }
    }

    // MARK: - Property
    private let stage = RecordingStage()
    private let machine = RecordingMachine()
    private let desktop: Desktop

    // MARK: - Initializer
    init() {
        stage.size = machine.areas[0].size
        desktop = Desktop(
            stage: stage,
            machine: machine,
            overlay: Overlay { _, _, _ in false },
            state: KeptState(folder: "shell")
        )
        desktop.bar = HostWindow.bar.height
        desktop.controls = HostWindow.bar.controlsWidth
    }

    // MARK: - Test
    @Test("a mod window's rounded corners show the desktop behind, under its shadow, just outside, the window inside")
    func window() async throws {
        // Given
        desktop.open(
            1,
            mod: "mod-a",
            name: "main",
            page: nil,
            size: Size(width: 720, height: 480),
            minimum: Size(width: 0, height: 0),
            bar: Layout.Bar(),
            title: "main",
            activates: true
        )
        desktop.setContent(1, Painted(.content))
        let frame = try #require(desktop.windowsNow().first { $0.id == 1 }?.frame)

        // When
        let picture = try await Self.picture(stage.laid, size: stage.size, behind: .behind)

        // Then
        let corners = Corner.of(frame, radius: Layout.radius)
        let outside = corners.map { picture.at($0.outside) }
        let inside = corners.map { picture.at($0.inside) }
        #expect(
            outside.allSatisfy { $0.shades(.behind) }
                && !inside.prefix(2).contains { $0.shades(.behind) } && Array(inside.suffix(2)) == [.content, .content],
            "a window's corners show the desktop under its shadow outside, the window inside: \(outside) \(inside)"
        )
    }

    @Test("a panel window in the bar, a capsule, shows the desktop behind just outside its ends and itself inside")
    func capsule() async throws {
        // Given
        desktop.openPanel(5, mod: "status-bar", name: "bar", size: Size(width: 200, height: 24))
        desktop.setContent(5, Painted(.content))
        let frame = try #require(desktop.panelsRead(Desktop.local).first { $0.id == 5 }?.frame)

        // When
        let picture = try await Self.picture(stage.laid, size: stage.size, behind: .behind)

        // Then
        let corners = Corner.of(frame, radius: Layout.panelRadius(frame))
        let outside = corners.map { picture.at($0.outside) }
        let inside = corners.map { picture.at($0.inside) }
        #expect(
            outside == Array(repeating: .behind, count: 4) && inside == Array(repeating: .content, count: 4),
            "a capsule shows the desktop behind just outside its ends and itself inside: \(frame) \(outside) \(inside)"
        )
    }

    @Test("an overlay window's page rounded by its own drawing is clear just outside its corners: nothing laid under")
    func overlay() async throws {
        // Given
        desktop.openFloating(2, mod: "switcher", name: "switcher", size: Size(width: 400, height: 300), activates: true)
        desktop.setContent(2, Painted(.overlay, radius: Layout.radius))
        let size = try #require(desktop.floatingNow().first { $0.id == 2 }?.frame.size)

        // When
        let picture = try await Self.picture(desktop.floatingLaid(2), size: size, behind: nil)

        // Then
        let corners = Corner.of(Rect(x: 0, y: 0, size: size), radius: Layout.radius)
        #expect(
            corners.map { picture.at($0.outside) } == Array(repeating: .clear, count: 4)
                && corners.map { picture.at($0.inside) } == Array(repeating: .overlay, count: 4),
            "an overlay window's page rounded by its own drawing is clear just outside its corners: nothing laid under"
        )
    }

    // MARK: - Private
    // The picture a real stage makes of `layers` laid over a page of the colour `behind`, `size` big, a pixel a point.
    private static func picture(_ layers: [Stage.Layer], size: Size, behind: Pixel?) async throws -> Picture {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let host = HostWindow(
            kind: .titled,
            size: CGSize(width: size.width, height: size.height),
            title: "Host",
            activates: false
        )
        host.frame = CGRect(origin: CGPoint(x: -10000, y: -10000), size: host.frame.size)
        host.hide()
        let stage = Stage()
        stage.place(in: host)
        defer {
            stage.close()
            host.close()
        }
        let whole = Rect(x: 0, y: 0, size: size)
        let laid = (behind.map { [Stage.Layer.page(Painted($0), rect: whole, input: [])] } ?? []) + layers
        stage.lay(laid)
        let png = try await stage.capture(laid, rect: whole, scale: 1)
        return try #require(Picture(png))
    }
}
