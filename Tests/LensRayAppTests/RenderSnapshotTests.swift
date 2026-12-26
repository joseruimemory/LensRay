import AppKit
import ImageIO
import ObjectiveC
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import LensRayApp

/// Visual check without a screen: renders the window offscreen (SwiftUI ImageRenderer) with no image, with an image
/// loaded (armed) and with a result, light and dark, in Portuguese and in English, into two contact sheets.
/// Runs only when RAYGUN_RENDER_DIR names an output folder; a normal `swift test` skips it.
/// English comes from the String Catalog compiled with xcstringstool into a bundle that has only en.lproj, which the
/// test puts in place of the main bundle while it renders.
@MainActor
final class RenderSnapshotTests: XCTestCase {
    private static let repo = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testContactSheets() async throws {
        guard let dir = ProcessInfo.processInfo.environment["RAYGUN_RENDER_DIR"] else {
            throw XCTSkip("set RAYGUN_RENDER_DIR to render the contact sheets")
        }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        _ = UserDefaults.standard.bool(forKey: "raygun.render") // fix the defaults domain before any bundle swap

        try await renderSheet(to: out.appendingPathComponent("LensRay-pt.png"))
        let english = try Self.englishOnlyBundle()
        try await MainBundleSwap.with(english) {
            try await renderSheet(to: out.appendingPathComponent("LensRay-en.png"))
        }
    }

    private func renderSheet(to url: URL) async throws {
        let suite = TestDefaults() // every sheet starts from a fresh install, in defaults of the tests' own
        defer { suite.remove() }
        let source = try Self.gradientPNG(width: 300, height: 200)
        defer { try? FileManager.default.removeItem(at: source.deletingLastPathComponent()) }
        let empty = LensRayViewModel(defaults: suite.defaults)
        let armed = LensRayViewModel(defaults: suite.defaults)
        let shot = LensRayViewModel(defaults: suite.defaults)
        let all = [empty, armed, shot]
        for vm in all { vm.isMuted = true }
        armed.loadSourceURL(source)
        shot.loadSourceURL(source)
        shot.zapCurrent()
        for _ in 0..<1000 where shot.isZapping || shot.showChamberFlash {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertNotNil(shot.currentOutputURL, "the ZAP gave a result")

        let row = { (scheme: ColorScheme) in
            HStack(spacing: 0) {
                ForEach(all.indices, id: \.self) { i in
                    LensRayView(vm: all[i])
                }
            }
            .environment(\.colorScheme, scheme)
        }
        let sheet = VStack(spacing: 0) { row(.light); row(.dark) }
            .environment(\.locale, Locale(identifier: Bundle.main.preferredLocalizations.first ?? "pt-PT"))
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        let png = try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try png.write(to: url)
        for vm in all { vm.clearChamber() }
    }

    static func gradientPNG(width: Int, height: Int) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("lensray-render-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("sample.png")
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let gradient = CGGradient(colorsSpace: cs, colors: [
            CGColor(colorSpace: cs, components: [0.10, 0.18, 0.92, 1])!,
            CGColor(colorSpace: cs, components: [0.98, 0.70, 0.08, 1])!,
        ] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: width, y: height), options: [])
        for i in 0..<6 { // a few bars for the lens to bend
            ctx.setFillColor(CGColor(colorSpace: cs, components: [0.08, 0.08, 0.10, 1])!)
            ctx.fill(CGRect(x: 20 + i * 48, y: 0, width: 10, height: height))
        }
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return url
    }

    /// The catalog compiled for English only, in a bundle whose sole localization is en.
    static func englishOnlyBundle() throws -> Bundle {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("raygun-en-\(UUID().uuidString).bundle")
        let resources = root.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        let plist: [String: Any] = ["CFBundleDevelopmentRegion": "en", "CFBundleIdentifier": "raygun.render.en"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: root.appendingPathComponent("Contents/Info.plist"))
        let compile = Process()
        compile.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        compile.arguments = ["xcstringstool", "compile", repo.appendingPathComponent("Resources/Localizable.xcstrings").path,
                             "--output-directory", resources.path, "--language", "en"]
        try compile.run()
        compile.waitUntilExit()
        XCTAssertEqual(compile.terminationStatus, 0)
        return try XCTUnwrap(Bundle(url: root))
    }
}

/// Swaps `Bundle.main` for another bundle while a block runs (test-only).
@MainActor
enum MainBundleSwap {
    nonisolated(unsafe) static var replacement: Bundle?

    static func with(_ bundle: Bundle, _ body: () async throws -> Void) async throws {
        replacement = bundle
        let original = class_getClassMethod(Bundle.self, #selector(getter: Bundle.main))!
        let swapped = class_getClassMethod(MainBundleSwapTarget.self, #selector(MainBundleSwapTarget.raygunMain))!
        method_exchangeImplementations(original, swapped)
        defer { method_exchangeImplementations(original, swapped) }
        try await body()
    }
}

final class MainBundleSwapTarget: NSObject {
    @objc class func raygunMain() -> Bundle { MainBundleSwap.replacement! }
}
