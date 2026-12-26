import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum LensMode: String, CaseIterable, Identifiable, Sendable {
    case refraction
    case caustic
    case projection

    public var id: String { rawValue }

    public var code: String {
        switch self {
        case .refraction: return "01"
        case .caustic: return "02"
        case .projection: return "03"
        }
    }

    public var title: String {
        switch self {
        case .refraction: return String(localized: "Refracção")
        case .caustic: return String(localized: "Cáustica")
        case .projection: return String(localized: "Projecção")
        }
    }

    public var shortSpec: String {
        switch self {
        case .refraction: return String(localized: "01 · Refracção — vidro livre h(x,y)")
        case .caustic: return String(localized: "02 · Cáustica — Fresnel + Gaussiana")
        case .projection: return String(localized: "03 · Projecção — Magic Window inversa")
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
        case .wave: return String(localized: "ONDA")
        case .dune: return String(localized: "DUNA")
        case .crystal: return String(localized: "CRISTAL")
        }
    }

    public var subtitle: String {
        switch self {
        case .wave: return String(localized: "Suave")
        case .dune: return String(localized: "Orgânico")
        case .crystal: return String(localized: "Cúspide")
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
        case .unreadableImage(let u): return String(localized: "Não foi possível ler: \(u.lastPathComponent)")
        case .renderFailed: return String(localized: "Falha ao calcular a lente óptica.")
        case .writeFailed(let u): return String(localized: "Não foi possível guardar: \(u.lastPathComponent)")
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

/// Campo de altura contínuo de uma lente óptica de superfície livre `h(u, v)` em `[0, 1]²`.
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
        // The context draws into `rgba` through a pointer that is valid only inside this closure (RB-P2.6): passing
        // `&rgba` to the initializer gave a pointer the context kept using after the call returned.
        let drew = rgba.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(
                data: raw.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4,
                space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .high
            ctx.setFillColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drew else { return nil }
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

    /// Aplica lente óptica de superfície livre a `CGImage`.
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
        case .projection:
            outPixels = renderMagicWindowProjection(src: src, width: w, height: h, curvature: curvature, seed: seed)
        }

        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        var mutableOut = outPixels
        // The image is made while the pointer to `mutableOut` is valid (RB-P2.6), inside the closure.
        let finalImg = mutableOut.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(
                data: raw.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4,
                space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.makeImage()
        }
        guard let finalImg else {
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
        // Direcção fixa de luz rasante de estúdio para reflexo especular neutro no vidro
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

                // Modulação óptica Jacobiana 1 / |det(I + α·H)| (cáustica subtil nas convergências)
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

    @inline(__always)
    private static func fresnelTransmission(slopeX: Double, slopeY: Double, ior: Double) -> Double {
        let invLen = 1.0 / sqrt(slopeX * slopeX + slopeY * slopeY + 1.0)
        let cosI = max(0.05, invLen)
        let eta = 1.0 / ior
        let sinT2 = eta * eta * max(0.0, 1.0 - cosI * cosI)
        if sinT2 >= 1.0 { return 0.15 }
        let cosT = sqrt(1.0 - sinT2)
        let rs = (eta * cosI - cosT) / max(0.0001, eta * cosI + cosT)
        let rp = (cosI - eta * cosT) / max(0.0001, cosI + eta * cosT)
        return max(0.15, 1.0 - 0.5 * (rs * rs + rp * rp))
    }

    @inline(__always)
    private static func causticToneMap(_ linear: Double) -> UInt8 {
        let x = max(0.0, linear)
        let mapped = x / (1.0 + max(0.0, x - 1.0) * 0.72)
        let clamped = min(max(mapped, 0.0), 1.0)
        let srgb = clamped <= 0.0031308 ? (12.92 * clamped) : (1.055 * pow(clamped, 1.0 / 2.4) - 0.055)
        return UInt8(max(0, min(255, Int((srgb * 255.0).rounded()))))
    }

    /// Modo 02 — CÁUSTICA: raios sub-píxel jittered + Fresnel + dispersão de Cauchy + splat Gaussiano 3×3 + tone-map fílmico.
    private static func renderCausticProjection(src: [UInt8], width w: Int, height h: Int, field: FreeformLensField) -> [UInt8] {
        var accR = [Double](repeating: 0, count: w * h)
        var accG = [Double](repeating: 0, count: w * h)
        var accB = [Double](repeating: 0, count: w * h)

        let invW = 1.0 / Double(max(1, w))
        let invH = 1.0 / Double(max(1, h))
        let scale = Double(min(w, h))
        let beta = field.causticGain * scale * 5.2

        @inline(__always)
        func gaussianSplat(_ tx: Double, _ ty: Double, _ cr: Double, _ cg: Double, _ cb: Double) {
            let cx = Int(tx.rounded())
            let cy = Int(ty.rounded())
            for oy in -1...1 {
                let py = cy + oy
                if py < 0 || py >= h { continue }
                let dy = Double(py) - ty
                let dy2 = dy * dy
                let rowOff = py * w
                for ox in -1...1 {
                    let px = cx + ox
                    if px < 0 || px >= w { continue }
                    let dx = Double(px) - tx
                    let wt = exp(-0.85 * (dx * dx + dy2))
                    let idx = rowOff + px
                    accR[idx] += cr * wt
                    accG[idx] += cg * wt
                    accB[idx] += cb * wt
                }
            }
        }

        @inline(__always)
        func hash2(_ x: Int, _ y: Int, _ s: Int) -> Double {
            var v = UInt64(bitPattern: Int64(x &* 374761393 &+ y &* 668265263 &+ s &* 1442695041))
            v = (v ^ (v >> 13)) &* 1274126177
            return Double((v ^ (v >> 16)) & 0xFFFF) / 65535.0
        }

        let subSamples = 2
        let normFactor = 1.0 / (Double(subSamples) * 3.1)

        for y in 0..<h {
            let rowBase = y * w * 4
            for x in 0..<w {
                let idx = rowBase + x * 4
                let sr = pow(Double(src[idx]) / 255.0, 2.0) * normFactor
                let sg = pow(Double(src[idx + 1]) / 255.0, 2.0) * normFactor
                let sb = pow(Double(src[idx + 2]) / 255.0, 2.0) * normFactor

                for s in 0..<subSamples {
                    let px = Double(x) + (Double(s) + hash2(x, y, s)) / Double(subSamples)
                    let py = Double(y) + hash2(y, x, s + 7)
                    let g = field.evalGradient(u: px * invW, v: py * invH)
                    let tr = fresnelTransmission(slopeX: g.hx * 0.25, slopeY: g.hy * 0.25, ior: 1.51)
                    let flux = tr * tr
                    let dx = g.hx * beta
                    let dy = g.hy * beta
                    gaussianSplat(px + dx * 0.95, py + dy * 0.95, sr * flux, 0, 0)
                    gaussianSplat(px + dx, py + dy, 0, sg * flux, 0)
                    gaussianSplat(px + dx * 1.06, py + dy * 1.06, 0, 0, sb * flux)
                }
            }
        }

        var out = [UInt8](repeating: 255, count: w * h * 4)
        for p in 0..<(w * h) {
            let o = p * 4
            out[o]     = causticToneMap(accR[p] * 1.42)
            out[o + 1] = causticToneMap(accG[p] * 1.42)
            out[o + 2] = causticToneMap(accB[p] * 1.45)
            out[o + 3] = 255
        }
        return out
    }

    /// Modo 03 — PROJECÇÃO (Magic Window): resolve potencial inverso de Poisson ∇²φ = (1 - I)
    /// e projecta luz solar pura através da lente transparente esculpida sobre uma parede escura!
    private static func renderMagicWindowProjection(src: [UInt8], width w: Int, height h: Int, curvature: LensCurvature, seed: UInt64) -> [UInt8] {
        let gridW = 140
        let gridH = max(48, Int((Double(gridW) * Double(h) / Double(max(1, w))).rounded()))
        let gCount = gridW * gridH
        var target = [Double](repeating: 0, count: gCount)
        var meanLuma = 0.0

        for gy in 0..<gridH {
            let sy = min(h - 1, Int((Double(gy) + 0.5) / Double(gridH) * Double(h)))
            for gx in 0..<gridW {
                let sx = min(w - 1, Int((Double(gx) + 0.5) / Double(gridW) * Double(w)))
                let p = (sy * w + sx) * 4
                let luma = (0.299 * Double(src[p]) + 0.587 * Double(src[p + 1]) + 0.114 * Double(src[p + 2])) / 255.0
                let shaped = 0.08 + 0.92 * pow(luma, 1.35)
                target[gy * gridW + gx] = shaped
                meanLuma += shaped
            }
        }
        meanLuma = max(0.05, meanLuma / Double(gCount))
        for i in 0..<gCount { target[i] /= meanLuma }

        var phi = [Double](repeating: 0, count: gCount)
        let omega = 1.65
        let iterations = curvature == .wave ? 32 : (curvature == .dune ? 56 : 78)
        for _ in 0..<iterations {
            for color in 0..<2 {
                for y in 1..<(gridH - 1) {
                    let row = y * gridW
                    let startX = 1 + ((y + color) & 1)
                    for x in stride(from: startX, to: gridW - 1, by: 2) {
                        let idx = row + x
                        let avg = 0.25 * (phi[idx - 1] + phi[idx + 1] + phi[idx - gridW] + phi[idx + gridW])
                        let rhs = (1.0 - target[idx]) * 0.25
                        phi[idx] = phi[idx] + omega * ((avg - rhs) - phi[idx])
                    }
                }
            }
            for x in 0..<gridW {
                phi[x] = phi[gridW + x]
                phi[(gridH - 1) * gridW + x] = phi[(gridH - 2) * gridW + x]
            }
            for y in 0..<gridH {
                phi[y * gridW] = phi[y * gridW + 1]
                phi[y * gridW + gridW - 1] = phi[y * gridW + gridW - 2]
            }
        }

        var rng = LensRNG(seed: seed)
        let microField = FreeformLensField(curvature: curvature, seed: seed ^ 0x5A5A_A5A5_1357_9BDF)
        let sunAngle = rng.range(0, 2.0 * .pi)
        let sunCos = cos(sunAngle)
        let sunSin = sin(sunAngle)
        let sunTilt = rng.range(0.18, 0.52)
        let sunGrad = rng.range(0.24, 0.42)
        let focusFactor = rng.range(0.84, 1.28)
        let ior = rng.range(1.46, 1.62)
        let warmth = rng.range(-0.14, 0.16)
        let contrastScale = rng.range(0.88, 1.16)

        var flux = [Double](repeating: 0.0, count: w * h)
        let minDim = Double(min(w, h))
        let dispGain = (curvature == .wave ? 1.55 : (curvature == .dune ? 1.25 : 1.05)) * focusFactor * (Double(w) / Double(gridW))
        let microScale: Double = switch curvature {
        case .wave: 0.90
        case .dune: 1.25
        case .crystal: 1.60
        }
        let microGain = microField.causticGain * minDim * microScale
        let invW = 1.0 / Double(max(1, w))
        let invH = 1.0 / Double(max(1, h))
        let scaleX = Double(gridW - 2) / Double(max(1, w))
        let scaleY = Double(gridH - 2) / Double(max(1, h))

        @inline(__always)
        func samplePhi(_ gx: Double, _ gy: Double) -> Double {
            let cx = min(max(gx, 0.0), Double(gridW - 1))
            let cy = min(max(gy, 0.0), Double(gridH - 1))
            let x0 = Int(cx), y0 = Int(cy)
            let x1 = min(x0 + 1, gridW - 1), y1 = min(y0 + 1, gridH - 1)
            let fx = cx - Double(x0), fy = cy - Double(y0)
            let v00 = phi[y0 * gridW + x0]
            let v10 = phi[y0 * gridW + x1]
            let v01 = phi[y1 * gridW + x0]
            let v11 = phi[y1 * gridW + x1]
            return (v00 * (1 - fx) + v10 * fx) * (1 - fy) + (v01 * (1 - fx) + v11 * fx) * fy
        }

        for y in 0..<h {
            let v = (Double(y) + 0.5) * invH
            for x in 0..<w {
                let u = (Double(x) + 0.5) * invW
                // Micro-relevo cáustico orgânico dependente da semente + iluminação solar direccional
                let mg = microField.evalGradient(u: u, v: v)
                let microDx = mg.hx * microGain
                let microDy = mg.hy * microGain
                let sunIllum = max(0.55, 1.0 + sunGrad * ((u - 0.5) * sunCos + (v - 0.5) * sunSin))

                for sy in 0..<2 {
                    for sx in 0..<2 {
                        let px = Double(x) + (Double(sx) + 0.5) * 0.5
                        let py = Double(y) + (Double(sy) + 0.5) * 0.5
                        let gx = px * scaleX + 0.5
                        let gy = py * scaleY + 0.5
                        let dphidx = samplePhi(gx + 0.5, gy) - samplePhi(gx - 0.5, gy)
                        let dphidy = samplePhi(gx, gy + 0.5) - samplePhi(gx, gy - 0.5)
                        let tx = px + dphidx * dispGain + microDx
                        let ty = py + dphidy * dispGain + microDy
                        let ix = Int(floor(tx)), iy = Int(floor(ty))
                        let fx = tx - Double(ix), fy = ty - Double(iy)
                        let tr = fresnelTransmission(
                            slopeX: dphidx * 0.34 + mg.hx * 0.14 + sunCos * sunTilt,
                            slopeY: dphidy * 0.34 + mg.hy * 0.14 + sunSin * sunTilt,
                            ior: ior
                        )
                        let energy = 0.25 * tr * sunIllum
                        if ix >= 0, ix < w, iy >= 0, iy < h { flux[iy * w + ix] += energy * (1 - fx) * (1 - fy) }
                        if ix + 1 >= 0, ix + 1 < w, iy >= 0, iy < h { flux[iy * w + ix + 1] += energy * fx * (1 - fy) }
                        if ix >= 0, ix < w, iy + 1 >= 0, iy + 1 < h { flux[(iy + 1) * w + ix] += energy * (1 - fx) * fy }
                        if ix + 1 >= 0, ix + 1 < w, iy + 1 >= 0, iy + 1 < h { flux[(iy + 1) * w + ix + 1] += energy * fx * fy }
                    }
                }
            }
        }

        var out = [UInt8](repeating: 255, count: w * h * 4)
        let gain = (curvature == .crystal ? 0.94 : 0.82) * contrastScale
        let rTint = 1.06 + warmth
        let gTint = 0.99 + warmth * 0.15
        let bTint = 0.88 - warmth * 0.85
        for p in 0..<(w * h) {
            let f = flux[p] * gain
            let o = p * 4
            out[o]     = causticToneMap(0.014 + f * rTint)
            out[o + 1] = causticToneMap(0.018 + f * gTint)
            out[o + 2] = causticToneMap(0.024 + f * bTint)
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
        let tag = mode == .refraction ? "lens" : (mode == .caustic ? "caustic" : "magic")
        let hex = String(format: "%04x", UInt16(truncatingIfNeeded: seed))
        let first = dir.appendingPathComponent("\(base)-\(tag)-\(hex).jpg")
        if !FileManager.default.fileExists(atPath: first.path) { return first }
        for n in 2...999 {
            let cand = dir.appendingPathComponent("\(base)-\(tag)-\(hex)-\(n).jpg")
            if !FileManager.default.fileExists(atPath: cand.path) { return cand }
        }
        return dir.appendingPathComponent("\(base)-\(tag)-\(UUID().uuidString.prefix(8).lowercased()).jpg")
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
