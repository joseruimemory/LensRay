import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import LensRayCore

/// Guard for the engine's output, portable across Macs (audit RGA-05): each mode × curvature × seed, plus one image
/// wider than the 2200 px working edge, is rendered from a synthetic image and compared, pixel by pixel, with a
/// reference PNG in `References/` (largest channel difference at most 2 of 255). The references were recorded from the
/// engine of the `withUnsafeMutableBytes` change (RB-P2.6), in the same run where the SHA-256 digests recorded before
/// that change still passed. To record them again (only after an intended change to the output):
/// RAYGUN_RECORD_REFERENCES=1 swift test.
final class RenderReferenceTests: XCTestCase {
    private static let references = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("References")
    private static let tolerance = 2

    private func syntheticImage(width w: Int, height h: Int) throws -> CGImage {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try XCTUnwrap(CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        for y in 0..<h {
            for x in 0..<w {
                let t = CGFloat(x * 3 + y * 2) / CGFloat(w * 3 + h * 2)
                let alpha: CGFloat = (x < 12 && y < 12) ? 0 : 1
                ctx.setFillColor(CGColor(colorSpace: cs, components: [t, 1 - t, 0.5 + 0.5 * sin(CGFloat(x) / 7), alpha])!)
                ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        return try XCTUnwrap(ctx.makeImage())
    }

    /// RGBA8, premultiplied, sRGB: the same layout for the render and the reference, whatever their encoding.
    private func rgba(_ image: CGImage) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                      bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        XCTAssertTrue(ok)
        return bytes
    }

    func testEveryModeMatchesItsReference() throws {
        let src = try syntheticImage(width: 160, height: 120)
        var renders: [(String, CGImage)] = []
        for seed: UInt64 in [42, 0xBEEF] {
            for mode in LensMode.allCases {
                for curvature in LensCurvature.allCases {
                    let out = try LensEngine.render(image: src, mode: mode, curvature: curvature, seed: seed)
                    renders.append(("\(mode.rawValue)-\(curvature.rawValue)-\(String(seed, radix: 16))", out))
                }
            }
        }
        let wide = try syntheticImage(width: 2400, height: 90)
        renders.append(("refraction-wide", try LensEngine.render(image: wide, mode: .refraction, curvature: .wave, seed: 7)))

        let record = ProcessInfo.processInfo.environment["RAYGUN_RECORD_REFERENCES"] == "1"
        if record { try FileManager.default.createDirectory(at: Self.references, withIntermediateDirectories: true) }
        for (tag, out) in renders {
            let name = "\(tag).png"
            let url = Self.references.appendingPathComponent(name)
            if record {
                let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
                CGImageDestinationAddImage(dest, out, nil)
                XCTAssertTrue(CGImageDestinationFinalize(dest))
                continue
            }
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil), "missing reference \(name)")
            let reference = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            XCTAssertEqual(out.width, reference.width, name)
            XCTAssertEqual(out.height, reference.height, name)
            let got = try rgba(out), want = try rgba(reference)
            guard got.count == want.count else { continue }
            var worst = 0
            for i in 0..<got.count { worst = max(worst, abs(Int(got[i]) - Int(want[i]))) }
            XCTAssertLessThanOrEqual(worst, Self.tolerance, "\(name): largest channel difference \(worst)")
        }
    }
}
