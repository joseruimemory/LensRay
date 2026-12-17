import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import LensRayCore

final class LensEngineTests: XCTestCase {
    private func makeCheckerPhoto(width: Int, height: Int) throws -> URL {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        for y in stride(from: 0, to: height, by: 20) {
            for x in stride(from: 0, to: width, by: 20) {
                let even = ((x / 20) + (y / 20)) % 2 == 0
                ctx.setFillColor(CGColor(colorSpace: cs, components: even ? [0.92, 0.88, 0.80, 1] : [0.16, 0.24, 0.36, 1])!)
                ctx.fill(CGRect(x: x, y: y, width: 20, height: 20))
            }
        }
        let img = ctx.makeImage()!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lensray-src-\(UUID().uuidString).png")
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, img, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return url
    }

    private func extractBytes(_ img: CGImage) -> [UInt8] {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        var buf = [UInt8](repeating: 0, count: img.width * img.height * 4)
        let ctx = CGContext(data: &buf, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        return buf
    }

    func testRefractionDeterminismAndSeedVariation() throws {
        let srcURL = try makeCheckerPhoto(width: 160, height: 120)
        defer { try? FileManager.default.removeItem(at: srcURL) }
        let src = try XCTUnwrap(LensEngine.loadOrientedImage(from: srcURL))

        let r1a = try LensEngine.render(image: src, mode: .refraction, curvature: .dune, seed: 42)
        let r1b = try LensEngine.render(image: src, mode: .refraction, curvature: .dune, seed: 42)
        let r2  = try LensEngine.render(image: src, mode: .refraction, curvature: .dune, seed: 99)

        XCTAssertEqual(r1a.width, 160)
        XCTAssertEqual(r1a.height, 120)
        XCTAssertEqual(extractBytes(r1a), extractBytes(r1b), "A mesma seed deve reproduzir exactamente a mesma lente")
        XCTAssertNotEqual(extractBytes(r1a), extractBytes(r2), "Seeds diferentes devem gerar curvas aleatórias distintas")
    }

    func testCausticProjectionWritesLuminousOutput() throws {
        let srcURL = try makeCheckerPhoto(width: 160, height: 120)
        let outDir = FileManager.default.temporaryDirectory.appendingPathComponent("lensray-out-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: srcURL)
            try? FileManager.default.removeItem(at: outDir)
        }

        let res = try LensEngine.zap(url: srcURL, mode: .caustic, curvature: .crystal, seed: 0xBEEF, outputDirectory: outDir)
        XCTAssertEqual(res.width, 160)
        XCTAssertEqual(res.height, 120)
        XCTAssertGreaterThan(res.outputBytes, 800)
        XCTAssertTrue(res.outputURL.lastPathComponent.contains("-caustic-beef"))

        let outImg = try XCTUnwrap(LensEngine.loadOrientedImage(from: res.outputURL))
        let bytes = extractBytes(outImg)
        let maxLuma = stride(from: 0, to: bytes.count, by: 4).map { bytes[$0] }.max() ?? 0
        XCTAssertGreaterThan(maxLuma, 140, "A projecção cáustica deve produzir zonas luminosas visíveis")
    }

    func testMagicWindowProjectionSolvesPoissonAndFocusesLight() throws {
        let srcURL = try makeCheckerPhoto(width: 160, height: 120)
        let outDir = FileManager.default.temporaryDirectory.appendingPathComponent("lensray-proj-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: srcURL)
            try? FileManager.default.removeItem(at: outDir)
        }

        let res = try LensEngine.zap(url: srcURL, mode: .projection, curvature: .dune, seed: 0xCAFE, outputDirectory: outDir)
        XCTAssertEqual(res.width, 160)
        XCTAssertEqual(res.height, 120)
        XCTAssertTrue(res.outputURL.lastPathComponent.contains("-magic-cafe"))

        let outImg = try XCTUnwrap(LensEngine.loadOrientedImage(from: res.outputURL))
        let bytes = extractBytes(outImg)
        let lumas = stride(from: 0, to: bytes.count, by: 4).map { Int(bytes[$0]) }
        let maxL = lumas.max() ?? 0
        let minL = lumas.min() ?? 255
        XCTAssertGreaterThan(maxL - minL, 60, "A projecção solar (Magic Window) deve produzir contraste nítido entre zonas de luz focada e sombra")
    }

    func testMagicWindowProjectionHasVisibleSeedVariation() throws {
        let srcURL = try makeCheckerPhoto(width: 160, height: 120)
        defer { try? FileManager.default.removeItem(at: srcURL) }
        let src = try XCTUnwrap(LensEngine.loadOrientedImage(from: srcURL))

        let p1a = try LensEngine.render(image: src, mode: .projection, curvature: .dune, seed: 0x1111)
        let p1b = try LensEngine.render(image: src, mode: .projection, curvature: .dune, seed: 0x1111)
        let p2  = try LensEngine.render(image: src, mode: .projection, curvature: .dune, seed: 0x9999)

        let b1a = extractBytes(p1a)
        let b1b = extractBytes(p1b)
        let b2  = extractBytes(p2)
        XCTAssertEqual(b1a, b1b, "A mesma seed deve produzir exactamente a mesma projecção")

        var totalDiff = 0
        var maxDiff = 0
        for i in stride(from: 0, to: b1a.count, by: 4) {
            let d = abs(Int(b1a[i]) - Int(b2[i])) + abs(Int(b1a[i + 1]) - Int(b2[i + 1])) + abs(Int(b1a[i + 2]) - Int(b2[i + 2]))
            totalDiff += d
            if d > maxDiff { maxDiff = d }
        }
        let meanDiff = Double(totalDiff) / Double((b1a.count / 4) * 3)
        XCTAssertGreaterThan(meanDiff, 4.0, "Seeds diferentes na Projecção devem criar variação óptica perceptível (meanDiff=\(meanDiff))")
        XCTAssertGreaterThan(maxDiff, 45, "Seeds diferentes na Projecção devem variar picos cáusticos (maxDiff=\(maxDiff))")
    }
}
