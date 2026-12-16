//
//  SurfacePageTests.swift
//  DeckitWebTests
//
//  Created by JSilver on 12/15/26.
//

import AppKit
import Foundation
import Testing
import WebKit
@testable import DeckitWeb

// A surface page in a window off screen that is never shown, in an app that is never activated.
@MainActor
@Suite(.serialized)
struct SurfacePageTests {
    // MARK: - Test
    @Test(
        "a surface's picture is clear where its document draws nothing, as an overlay over its page is",
        .timeLimit(.minutes(1))
    )
    func aPictureIsClearWhereNothingDraws() async throws {
        // Given
        NSApplication.shared.setActivationPolicy(.prohibited)
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 200, height: 100),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        let page = SurfacePage(name: "surface", configuration: WKWebViewConfiguration(), reader: nil) { _, _, _ in }
        page.web.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
        window.contentView?.addSubview(page.web)
        let html = """
            <style>html, body { margin: 0; background: transparent; }</style>
            <div style="width: 100px; height: 100px; background: rgb(255, 0, 0)"></div>
            """
        page.web.loadHTMLString(html, baseURL: nil)
        // When
        var picture: CGImage?
        for _ in 0..<100 {
            picture = await page.picture()
            if let picture, alpha(of: picture, atX: 0.25) == 255 { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        // Then
        let taken = try #require(picture)
        #expect(alpha(of: taken, atX: 0.25) == 255)
        #expect(alpha(of: taken, atX: 0.75) == 0)
        page.close()
        withExtendedLifetime(window) {}
    }

    // MARK: - Private
    // The alpha of `image` at `x` of its width, from its left, in its middle row.
    private func alpha(of image: CGImage, atX x: CGFloat) -> UInt8? {
        var pixel: [UInt8] = [0, 0, 0, 0]
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: &pixel,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        context.draw(
            image,
            in: CGRect(x: -(width * x).rounded(), y: -(height / 2).rounded(), width: width, height: height)
        )
        return pixel[3]
    }
}
