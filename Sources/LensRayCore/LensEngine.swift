import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum LensMode: String, CaseIterable, Identifiable, Sendable {
    case refraction
    case caustic

    public var id: String { rawValue }

    public var code: String {
        switch self {
        case .refraction: return "01"
        case .caustic: return "02"
        }
    }

    public var title: String {
        switch self {
        case .refraction: return "Refracção"
        case .caustic: return "Cáustica"
        }
    }

    public var shortSpec: String {
        switch self {
        case .refraction: return "01 · Refracção — vidro livre h(x,y)"
        case .caustic: return "02 · Cáustica — projecção ótica T(x)"
        }
    }
}

public enum LensCurvature: String, CaseIterable, Identifiable, Sendable {
    case wave
    case dune
    case crystal

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .wave: return "ONDA"
        case .dune: return "DUNA"
        case .crystal: return "CRISTAL"
        }
    }

    public var subtitle: String {
        switch self {
        case .wave: return "Suave"
        case .dune: return "Orgânico"
        case .crystal: return "Cúspide"
        }
    }

    public var sonicPitchMultiplier: Double {
        switch self {
        case .wave: return 1.12
        case .dune: return 0.98
        case .crystal: return 0.84
        }
    }
}

public struct LensResult: Sendable {
    public let sourceURL: URL
    public let outputURL: URL
    public let width: Int
    public let height: Int
    public let outputBytes: Int64
    public let mode: LensMode
    public let curvature: LensCurvature
    public let seed: UInt64

    public var seedHex: String {
        String(format: "#%04X", UInt16(truncatingIfNeeded: seed))
    }
}

public enum LensError: LocalizedError {
    case unreadableImage(URL)
    case renderFailed
    case writeFailed(URL)

    public var errorDescription: String? {
        switch self {
        case .unreadableImage(let u): return "Não foi possível ler: \(u.lastPathComponent)"
        case .renderFailed: return "Falha ao calcular a lente ótica."
        case .writeFailed(let u): return "Não foi possível gravar: \(u.lastPathComponent)"
        }
    }
}

/// Gerador determinístico rápido (SplitMix64) para esculpir lentes orgânicas aleatórias reproduzíveis por seed.
private struct LensRNG {
    var state: UInt64
    init(seed: UInt64) { self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }
    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) * (1.0 / Double(1 << 53))
    }
    mutating func range(_ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * nextDouble()
    }
}

/// Componente de superfície livre (onda suave rodada + cúpula/vale gaussiano orgânico).
private struct WaveTerm {
    let kx: Double
    let ky: Double
    let phase: Double
    let amp: Double
}

private struct DomeTerm {
    let cx: Double
    let cy: Double
    let invSigma2: Double
    let amp: Double
}

/// Campo de altura contínuo de uma lente ótica de superfície livre `h(u, v)` em `[0, 1]²`.
/// Combina ondas direcionais suaves com dunas/vales gaussianos assimétricos (como blocos de vidro esculpidos).
private struct FreeformLensField {
    let waves: [WaveTerm]
    let domes: [DomeTerm]
    let refractionGain: Double
    let causticGain: Double
    let sheenStrength: Double

    init(curvature: LensCurvature, seed: UInt64) {
        var rng = LensRNG(seed: seed)
        let waveCount: Int
        let domeCount: Int
        let baseFreq: ClosedRange<Double>
        switch curvature {
        case .wave:
            waveCount = 7
            domeCount = 4
            baseFreq = 2.6...6.4
            refractionGain = 0.0115
            causticGain = 0.0145
            sheenStrength = 0.14
        case .dune:
            waveCount = 10
            domeCount = 7
            baseFreq = 3.8...10.5
            refractionGain = 0.0175
            causticGain = 0.0215
            sheenStrength = 0.22
        case .crystal:
            waveCount = 13
            domeCount = 10
            baseFreq = 5.4...15.5
            refractionGain = 0.0230
            causticGain = 0.0285
            sheenStrength = 0.30
        }

        var wList: [WaveTerm] = []
        wList.reserveCapacity(waveCount)
        for i in 0..<waveCount {
            let angle = rng.range(0, .pi * 2.0)
            let freq = rng.range(baseFreq.lowerBound, baseFreq.upperBound) * (1.0 + Double(i) * 0.08)
            // Atenuação 1/f^1.35 para relevo escultórico suave (nunca ruído granulado)
            let amp = (rng.nextDouble() < 0.5 ? 1.0 : -1.0) * rng.range(0.55, 1.15) / pow(freq, 1.32)
            wList.append(WaveTerm(
                kx: cos(angle) * freq,
                ky: sin(angle) * freq,
                phase: rng.range(0, .pi * 2.0),
                amp: amp
            ))
        }
        self.waves = wList

        var dList: [DomeTerm] = []
        dList.reserveCapacity(domeCount)
        for _ in 0..<domeCount {
            let sigma = rng.range(curvature == .wave ? 0.17 : 0.11, curvature == .crystal ? 0.23 : 0.30)
            let sign = rng.nextDouble() < 0.5 ? 1.0 : -1.0
            let amp = sign * rng.range(0.18, 0.42) * sigma
            dList.append(DomeTerm(
                cx: rng.range(0.10, 0.90),
                cy: rng.range(0.10, 0.90),
                invSigma2: 1.0 / (sigma * sigma),
                amp: amp
            ))
        }
        self.domes = dList
    }

    /// Avalia gradiente analítico `(hx, hy)` e traço/determinante da Hessiana `(hxx, hyy, hxy)` em `(u, v)`.
    @inline(__always)
    func evalDerivatives(u: Double, v: Double) -> (hx: Double, hy: Double, hxx: Double, hyy: Double, hxy: Double) {
        var hx = 0.0, hy = 0.0, hxx = 0.0, hyy = 0.0, hxy = 0.0
        for w in waves {
            let arg = w.kx * u + w.ky * v + w.phase
            let s = sin(arg)
            let c = cos(arg)
            let aS = -w.amp * s
            let aC = -w.amp * c
            hx += aS * w.kx
            hy += aS * w.ky
            hxx += aC * w.kx * w.kx
            hyy += aC * w.ky * w.ky
            hxy += aC * w.kx * w.ky
        }
        for d in domes {
            let dx = u - d.cx
            let dy = v - d.cy
            let r2 = dx * dx + dy * dy
            let exponent = -0.5 * r2 * d.invSigma2
            if exponent < -10.0 { continue }
            let g = d.amp * exp(exponent)
            let k = d.invSigma2
            let kx = -k * dx
            let ky = -k * dy
            hx += g * kx
            hy += g * ky
            hxx += g * (kx * kx - k)
            hyy += g * (ky * ky - k)
            hxy += g * (kx * ky)
        }
        return (hx, hy, hxx, hyy, hxy)
    }

    /// Avalia apenas o gradiente `(hx, hy)` — caminho ultra-rápido para ray-splatting de cáusticas.
    @inline(__always)
    func evalGradient(u: Double, v: Double) -> (hx: Double, hy: Double) {
        var hx = 0.0, hy = 0.0
        for w in waves {
            let aS = -w.amp * sin(w.kx * u + w.ky * v + w.phase)
            hx += aS * w.kx
            hy += aS * w.ky
        }
        for d in domes {
            let dx = u - d.cx
            let dy = v - d.cy
            let exponent = -0.5 * (dx * dx + dy * dy) * d.invSigma2
            if exponent < -10.0 { continue }
            let factor = -d.amp * d.invSigma2 * exp(exponent)
            hx += factor * dx
            hy += factor * dy
        }
        return (hx, hy)
    }
}

public enum LensEngine {
    public static func randomSeed() -> UInt64 {
        UInt64.random(in: 1...UInt64.max)
    }

    public static func loadOrientedImage(from url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any]
        let w = (props?[kCGImagePropertyPixelWidth] as? Int) ?? 0
        let h = (props?[kCGImagePropertyPixelHeight] as? Int) ?? 0
        let maxDim = max(w, h)
        if maxDim > 0 {
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxDim
            ]
            if let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) {
                return img
            }
        }
        return CGImageSourceCreateImageAtIndex(src, 0, nil)
    }

    /// Limita aresta máxima de trabalho a 2200 px para resposta imediata de pistola sem perder nitidez fotográfica.
    private static func rasterizeSRGB(_ image: CGImage, maxEdge: Int = 2200) -> (pixels: [UInt8], width: Int, height: Int)? {
        let origW = image.width, origH = image.height
        let longest = max(origW, origH)
        let scale = longest > maxEdge ? Double(maxEdge) / Double(longest) : 1.0
        let w = max(1, Int((Double(origW) * scale).rounded()))
        let h = max(1, Int((Double(origH) * scale).rounded()))
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &rgba, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.setFillColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (rgba, w, h)
    }

    @inline(__always)
    private static func mirrorCoord(_ val: Double, maxVal: Int) -> Double {
        if maxVal <= 1 { return 0 }
        let limit = Double(maxVal - 1)
        var x = val
        if x < 0 { x = -x }
        let period = 2.0 * limit
        x = x.truncatingRemainder(dividingBy: period)
        if x > limit { x = period - x }
        return max(0.0, min(limit, x))
    }

    @inline(__always)
    private static func sampleBilinear(_ src: [UInt8], width w: Int, height h: Int, x: Double, y: Double) -> (Double, Double, Double) {
        let mx = mirrorCoord(x, maxVal: w)
        let my = mirrorCoord(y, maxVal: h)
        let x0 = Int(mx)
        let y0 = Int(my)
        let x1 = min(w - 1, x0 + 1)
        let y1 = min(h - 1, y0 + 1)
        let fx = mx - Double(x0)
        let fy = my - Double(y0)
        let w00 = (1.0 - fx) * (1.0 - fy)
        let w10 = fx * (1.0 - fy)
        let w01 = (1.0 - fx) * fy
        let w11 = fx * fy
        let i00 = (y0 * w + x0) * 4
        let i10 = (y0 * w + x1) * 4
        let i01 = (y1 * w + x0) * 4
        let i11 = (y1 * w + x1) * 4
        let r = Double(src[i00]) * w00 + Double(src[i10]) * w10 + Double(src[i01]) * w01 + Double(src[i11]) * w11
        let g = Double(src[i00 + 1]) * w00 + Double(src[i10 + 1]) * w10 + Double(src[i01 + 1]) * w01 + Double(src[i11 + 1]) * w11
        let b = Double(src[i00 + 2]) * w00 + Double(src[i10 + 2]) * w10 + Double(src[i01 + 2]) * w01 + Double(src[i11 + 2]) * w11
        return (r, g, b)
    }

    /// Aplica lente ótica de superfície livre a `CGImage`.
    public static func render(
        image: CGImage,
        mode: LensMode,
        curvature: LensCurvature,
        seed: UInt64
    ) throws -> CGImage {
        guard let (src, w, h) = rasterizeSRGB(image) else {
            throw LensError.renderFailed
        }
        let field = FreeformLensField(curvature: curvature, seed: seed)
        let outPixels: [UInt8]
        switch mode {
        case .refraction:
            outPixels = renderRefraction(src: src, width: w, height: h, field: field)
        case .caustic:
            outPixels = renderCausticProjection(src: src, width: w, height: h, field: field)
        }

        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        var mutableOut = outPixels
        guard let ctx = CGContext(
            data: &mutableOut, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let finalImg = ctx.makeImage() else {
            throw LensError.renderFailed
        }
        return finalImg
    }

    /// Modo 01 — REFRACÇÃO: olha através de uma lente orgânica esculpida h(x, y)
    /// com deslocamento Snell paraxial, modulação de intensidade Jacobiana e brilho Fresnel nas encostas.
    private static func renderRefraction(src: [UInt8], width w: Int, height h: Int, field: FreeformLensField) -> [UInt8] {
        var out = [UInt8](repeating: 255, count: w * h * 4)
        let invW = 1.0 / Double(max(1, w))
        let invH = 1.0 / Double(max(1, h))
        let scale = Double(min(w, h))
        let alpha = field.refractionGain
        let sheen = field.sheenStrength
        // Direção fixa de luz rasante de estúdio para reflexo especular neutro no vidro
        let lx = -0.58, ly = -0.68, lz = 0.45

        for y in 0..<h {
            let v = (Double(y) + 0.5) * invH
            let rowOff = y * w * 4
            for x in 0..<w {
                let u = (Double(x) + 0.5) * invW
                let d = field.evalDerivatives(u: u, v: v)

                // Refracção Snell paraxial T(x) = x + L(n-1)∇h(x)
                let sx = Double(x) + d.hx * alpha * scale * 5.2
                let sy = Double(y) + d.hy * alpha * scale * 5.2
                var (r, g, b) = sampleBilinear(src, width: w, height: h, x: sx, y: sy)

                // Modulação ótica Jacobiana 1 / |det(I + α·H)| (cáustica subtil nas convergências)
                let a = alpha * 0.42
                let det = (1.0 + a * d.hxx) * (1.0 + a * d.hyy) - (a * d.hxy) * (a * d.hxy)
                let density = max(0.74, min(1.36, 1.0 / sqrt(abs(det) + 0.28)))
                r *= density
                g *= density
                b *= density

                // Reflexo Fresnel acromático subtil nas encostas inclinadas da lente
                let slope2 = d.hx * d.hx + d.hy * d.hy
                let invN = 1.0 / sqrt(1.0 + slope2 * 0.12)
                let nx = -d.hx * 0.35 * invN
                let ny = -d.hy * 0.35 * invN
                let nz = invN
                let ndotl = max(0.0, nx * lx + ny * ly + nz * lz)
                let spec = pow(ndotl, 14.0) * sheen * 155.0
                let rim = min(1.0, slope2 * 0.015) * sheen * 18.0

                let idx = rowOff + x * 4
                out[idx]     = UInt8(max(0, min(255, Int((r + spec - rim).rounded()))))
                out[idx + 1] = UInt8(max(0, min(255, Int((g + spec - rim).rounded()))))
                out[idx + 2] = UInt8(max(0, min(255, Int((b + spec - rim).rounded()))))
                out[idx + 3] = 255
            }
        }
        return out
    }

    /// Modo 02 — CÁUSTICA: projecção direta de fotões (forward ray-splatting 2×2) através de h(x, y).
    /// Concentra raios da fotografia em dobras e cúspides luminosas reais onde det DT(x) -> 0.
    private static func renderCausticProjection(src: [UInt8], width w: Int, height h: Int, field: FreeformLensField) -> [UInt8] {
        var accR = [Float](repeating: 0, count: w * h)
        var accG = [Float](repeating: 0, count: w * h)
        var accB = [Float](repeating: 0, count: w * h)

        let invW = 1.0 / Double(max(1, w))
        let invH = 1.0 / Double(max(1, h))
        let scale = Double(min(w, h))
        let beta = field.causticGain * scale * 5.0
        let maxX = Double(w - 1)
        let maxY = Double(h - 1)
        let subOffsets: [(Double, Double)] = [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)]
        let rayWeight: Float = 0.25

        for y in 0..<h {
            let rowBase = y * w * 4
            for x in 0..<w {
                let idx = rowBase + x * 4
                // Converte para energia linear aproximada (γ = 2) para soma física correcta de fotões
                let sr = Float(src[idx]) * (1.0 / 255.0)
                let sg = Float(src[idx + 1]) * (1.0 / 255.0)
                let sb = Float(src[idx + 2]) * (1.0 / 255.0)
                let linR = (sr * sr + 0.015) * rayWeight
                let linG = (sg * sg + 0.015) * rayWeight
                let linB = (sb * sb + 0.015) * rayWeight

                for (ox, oy) in subOffsets {
                    let px = Double(x) + ox
                    let py = Double(y) + oy
                    let g = field.evalGradient(u: px * invW, v: py * invH)
                    let tx = px + g.hx * beta
                    let ty = py + g.hy * beta
                    if tx < 0 || tx >= maxX || ty < 0 || ty >= maxY { continue }

                    let ix = Int(tx)
                    let iy = Int(ty)
                    let fx = Float(tx - Double(ix))
                    let fy = Float(ty - Double(iy))
                    let w00 = (1.0 - fx) * (1.0 - fy)
                    let w10 = fx * (1.0 - fy)
                    let w01 = (1.0 - fx) * fy
                    let w11 = fx * fy

                    let p00 = iy * w + ix
                    let p10 = p00 + 1
                    let p01 = p00 + w
                    let p11 = p01 + 1

                    accR[p00] += linR * w00; accG[p00] += linG * w00; accB[p00] += linB * w00
                    accR[p10] += linR * w10; accG[p10] += linG * w10; accB[p10] += linB * w10
                    accR[p01] += linR * w01; accG[p01] += linG * w01; accB[p01] += linB * w01
                    accR[p11] += linR * w11; accG[p11] += linG * w11; accB[p11] += linB * w11
                }
            }
        }

        // Tone-mapping ótico suave (preserva o brilho nítido das cúspides cáusticas sem estourar o branco)
        var out = [UInt8](repeating: 255, count: w * h * 4)
        for p in 0..<(w * h) {
            let rLin = Double(accR[p])
            let gLin = Double(accG[p])
            let bLin = Double(accB[p])
            // Curva fílmica de compressão de altas-luzes (shoulder suave para cáusticas > 1.0)
            let rMapped = sqrt(rLin / (1.0 + 0.42 * rLin))
            let gMapped = sqrt(gLin / (1.0 + 0.42 * gLin))
            let bMapped = sqrt(bLin / (1.0 + 0.42 * bLin))
            let o = p * 4
            out[o]     = UInt8(max(0, min(255, Int((rMapped * 255.0).rounded()))))
            out[o + 1] = UInt8(max(0, min(255, Int((gMapped * 255.0).rounded()))))
            out[o + 2] = UInt8(max(0, min(255, Int((bMapped * 255.0).rounded()))))
            out[o + 3] = 255
        }
        return out
    }

    public static func uniqueOutputURL(
        for sourceURL: URL,
        mode: LensMode,
        seed: UInt64,
        in directory: URL? = nil
    ) -> URL {
        let dir = directory ?? sourceURL.deletingLastPathComponent()
        let base = sourceURL.deletingPathExtension().lastPathComponent
        let tag = mode == .refraction ? "lens" : "caustic"
        let hex = String(format: "%04x", UInt16(truncatingIfNeeded: seed))
        let first = dir.appendingPathComponent("\(base)-\(tag)-\(hex).jpg")
        if !FileManager.default.fileExists(atPath: first.path) { return first }
        for n in 2...999 {
            let cand = dir.appendingPathComponent("\(base)-\(tag)-\(hex)-\(n).jpg")
            if !FileManager.default.fileExists(atPath: cand.path) { return cand }
        }
        return dir.appendingPathComponent("\(base)-\(tag)-\(Int(Date().timeIntervalSince1970)).jpg")
    }

    public static func zap(
        url: URL,
        mode: LensMode,
        curvature: LensCurvature,
        seed: UInt64 = randomSeed(),
        outputDirectory: URL? = nil
    ) throws -> LensResult {
        guard let source = loadOrientedImage(from: url) else {
            throw LensError.unreadableImage(url)
        }
        let rendered = try render(image: source, mode: mode, curvature: curvature, seed: seed)
        let outURL = uniqueOutputURL(for: url, mode: mode, seed: seed, in: outputDirectory)
        guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw LensError.writeFailed(outURL)
        }
        let props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.92]
        CGImageDestinationAddImage(dest, rendered, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
            throw LensError.writeFailed(outURL)
        }
        let bytes = (try? FileManager.default.attributesOfItem(atPath: outURL.path)[.size] as? Int64) ?? 0
        return LensResult(
            sourceURL: url,
            outputURL: outURL,
            width: rendered.width,
            height: rendered.height,
            outputBytes: bytes,
            mode: mode,
            curvature: curvature,
            seed: seed
        )
    }
}
