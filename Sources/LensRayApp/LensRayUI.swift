import AVFoundation
import AppKit
import Carbon.HIToolbox
import ImageIO
import LensRayCore
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Design System Mate Mineral Neutro (DIN A6 · 340×480 · C1–C4)

enum LRTheme {
    private static func adaptive(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color { Color(nsColor: adaptiveNS(light: light, dark: dark)) }

    private static func adaptiveNS(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: c.3)
        }
    }

    static var chassis: Color { adaptive(light: (0.910, 0.910, 0.898, 1), dark: (0.133, 0.133, 0.129, 1)) }
    static var chassisTop: Color { adaptive(light: (0.925, 0.925, 0.914, 1), dark: (0.149, 0.149, 0.145, 1)) }
    static var nsChassis: NSColor { adaptiveNS(light: (0.910, 0.910, 0.898, 1), dark: (0.133, 0.133, 0.129, 1)) }

    static var chamber: Color { adaptive(light: (0.937, 0.937, 0.929, 1), dark: (0.153, 0.153, 0.149, 1)) }
    static var chamberBottom: Color { adaptive(light: (0.922, 0.922, 0.910, 1), dark: (0.137, 0.137, 0.133, 1)) }
    static var card: Color { adaptive(light: (0.965, 0.965, 0.957, 1), dark: (0.184, 0.184, 0.176, 1)) }
    static var recess: Color { adaptive(light: (0.878, 0.878, 0.867, 1), dark: (0.114, 0.114, 0.110, 1)) }
    static var keycap: Color { adaptive(light: (0.925, 0.925, 0.914, 1), dark: (0.200, 0.200, 0.192, 1)) }
    static var keycapHover: Color { adaptive(light: (0.890, 0.890, 0.875, 1), dark: (0.235, 0.235, 0.224, 1)) }

    static var ink: Color { adaptive(light: (0.122, 0.125, 0.118, 1), dark: (0.925, 0.925, 0.910, 1)) }
    static var inkSoft: Color { adaptive(light: (0.282, 0.286, 0.271, 1), dark: (0.792, 0.792, 0.769, 1)) }
    static var inkMuted: Color { adaptive(light: (0.431, 0.435, 0.420, 1), dark: (0.588, 0.588, 0.565, 1)) }
    static var hairline: Color { adaptive(light: (0.122, 0.125, 0.118, 0.10), dark: (0.925, 0.925, 0.910, 0.09)) }
    static var hairlineStrong: Color { adaptive(light: (0.122, 0.125, 0.118, 0.19), dark: (0.925, 0.925, 0.910, 0.17)) }

    static var rayVermilion: Color { adaptive(light: (0.839, 0.267, 0.235, 1), dark: (0.894, 0.345, 0.314, 1)) }
    static var rayVermilionPressed: Color { adaptive(light: (0.720, 0.200, 0.175, 1), dark: (0.765, 0.255, 0.225, 1)) }
    static var rayAmber: Color { adaptive(light: (0.824, 0.620, 0.220, 1), dark: (0.886, 0.690, 0.290, 1)) }
    static var plasmaMint: Color { adaptive(light: (0.310, 0.635, 0.455, 1), dark: (0.447, 0.784, 0.600, 1)) }

    static var chassisGradient: LinearGradient { LinearGradient(colors: [chassisTop, chassis], startPoint: .top, endPoint: .bottom) }
    static var chamberGradient: LinearGradient { LinearGradient(colors: [chamber, chamberBottom], startPoint: .top, endPoint: .bottom) }

    static let gridUnit: CGFloat = 20
    static let colWidth: CGFloat = 60
    static let gutter: CGFloat = 20
    static let margin: CGFloat = 20
    static let columnCount: Int = 4
    static let twoColWidth: CGFloat = 140
    static let windowWidth: CGFloat = 340
    static let windowHeight: CGFloat = 480
}

#if DEBUG
@Observable
@MainActor
final class LRGridDebug {
    static let shared = LRGridDebug()
    var isVisible: Bool = false
}

struct LRDebugGridOverlay: View {
    private var debug = LRGridDebug.shared
    var body: some View {
        if debug.isVisible {
            GeometryReader { geo in
                let col = LRTheme.colWidth, gap = LRTheme.gutter, step = col + gap, pad = LRTheme.margin
                let rows = Int(geo.size.height / LRTheme.gridUnit)
                ZStack(alignment: .topLeading) {
                    ForEach(1..<rows, id: \.self) { r in
                        Rectangle().fill(Color.red.opacity(r % 2 == 0 ? 0.14 : 0.07))
                            .frame(width: geo.size.width, height: 0.5).offset(y: CGFloat(r) * LRTheme.gridUnit)
                    }
                    ForEach(0..<LRTheme.columnCount, id: \.self) { i in
                        let x = pad + CGFloat(i) * step
                        Rectangle().fill(Color.blue.opacity(0.065)).frame(width: col, height: geo.size.height).offset(x: x)
                        Rectangle().fill(Color.red.opacity(0.28)).frame(width: 0.5, height: geo.size.height).offset(x: x)
                        Rectangle().fill(Color.red.opacity(0.16)).frame(width: 0.5, height: geo.size.height).offset(x: x + col)
                        Text("C\(i + 1)·\(Int(x + col))").font(.system(size: 8, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color.red.opacity(0.65)).offset(x: x + 2, y: 2)
                    }
                    Text("DIN A6 · 340×480 · 4 cols (60/20)")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color.red.opacity(0.75))
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(Color.white.opacity(0.65))
                        .offset(x: pad, y: geo.size.height - 16)
                }
            }
            .allowsHitTesting(false)
        }
    }
}
#endif

enum LRGrainCache {
    static let tile256: NSImage = {
        let size = 256
        var pixels = [UInt8](repeating: 128, count: size * size)
        var seed: UInt32 = 19360808
        @inline(__always) func nextRand() -> UInt32 {
            seed = seed &* 1664525 &+ 1013904223
            return seed >> 16
        }
        for i in 0..<pixels.count {
            let sum = Int(nextRand() & 0xFF) + Int(nextRand() & 0xFF) + Int(nextRand() & 0xFF)
            pixels[i] = UInt8(sum / 3)
        }
        let colorSpace = CGColorSpaceCreateDeviceGray()
        return pixels.withUnsafeMutableBytes { buf -> NSImage in
            guard let base = buf.baseAddress,
                  let ctx = CGContext(data: base, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size, space: colorSpace, bitmapInfo: CGImageAlphaInfo.none.rawValue),
                  let cg = ctx.makeImage() else { return NSImage(size: NSSize(width: size, height: size)) }
            return NSImage(cgImage: cg, size: NSSize(width: size, height: size))
        }
    }()
}

struct LRMatteGrainOverlay: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let opacity: Double = scheme == .dark ? 0.032 : 0.028
        Canvas(opaque: false, rendersAsynchronously: true) { context, size in
            let tile = context.resolve(Image(nsImage: LRGrainCache.tile256))
            let step: CGFloat = 128
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    context.draw(tile, in: CGRect(x: x, y: y, width: step, height: step))
                    x += step
                }
                y += step
            }
        }
        .blendMode(.overlay)
        .opacity(opacity)
        .allowsHitTesting(false)
    }
}

struct LRKeycapButtonStyle: ButtonStyle {
    var isActive: Bool = false
    var isCompact: Bool = false
    func makeBody(configuration: Configuration) -> some View { BodyView(configuration: configuration, isActive: isActive, isCompact: isCompact) }
    private struct BodyView: View {
        let configuration: Configuration; let isActive: Bool; let isCompact: Bool
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false
        var body: some View {
            let bg: Color = isActive ? LRTheme.ink : (configuration.isPressed ? LRTheme.recess : (isHovered && isEnabled ? LRTheme.keycapHover : LRTheme.keycap))
            let fg: Color = isActive ? LRTheme.card : (isHovered && isEnabled ? LRTheme.ink : LRTheme.inkSoft)
            configuration.label
                .font(.system(size: isCompact ? 10 : 11, weight: .medium))
                .foregroundColor(fg)
                .padding(.horizontal, isCompact ? 7 : 10)
                .frame(height: isCompact ? 24 : 28)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(bg))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(isActive ? LRTheme.ink : LRTheme.hairlineStrong, lineWidth: 1))
                .opacity(isEnabled ? 1.0 : 0.42)
                .offset(y: configuration.isPressed ? 0.5 : 0)
                .onHover { isHovered = $0 }
        }
    }
}

struct LRZapTriggerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { BodyView(configuration: configuration) }
    private struct BodyView: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false
        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundColor(isEnabled ? Color(red: 0.965, green: 0.965, blue: 0.957) : LRTheme.inkMuted)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(!isEnabled ? LRTheme.recess : (configuration.isPressed ? LRTheme.rayVermilionPressed : LRTheme.rayVermilion)))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(isEnabled ? Color.black.opacity(0.24) : LRTheme.hairlineStrong, lineWidth: 1))
                .scaleEffect(configuration.isPressed ? 0.97 : (isHovered && isEnabled ? 1.015 : 1.0))
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.12), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

@MainActor
enum LRDockIcon {
    private static var appearanceWatch: NSKeyValueObservation?
    static func showOpen() {
        apply()
        appearanceWatch = NSApp.observe(\.effectiveAppearance, options: [.new]) { _, _ in Task { @MainActor in apply() } }
    }
    private static func apply() {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let name = dark ? "AppIconOpen_Dark" : "AppIconOpen_Light"
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"), let image = NSImage(contentsOf: url) else { return }
        NSApp.applicationIconImage = image
    }
}

// MARK: - Motor Sonoro Unificado (05 Seco — Mola Dispersiva de 40 Estágios)

@MainActor
final class LRSoundEngine {
    static let shared = LRSoundEngine()
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex = 0
    private let format: AVAudioFormat
    private var isSetup = false
    private var bufferCache: [String: AVAudioPCMBuffer] = [:]
    private var idleStopTask: Task<Void, Never>?
    var isMuted: Bool = false

    private init() { self.format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)! }

    private func ensureStarted() {
        if !isSetup {
            for _ in 0..<4 {
                let p = AVAudioPlayerNode()
                engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format)
                players.append(p)
            }
            engine.mainMixerNode.outputVolume = 0.88
            isSetup = true
        }
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        for p in players where !p.isPlaying { p.play() }
    }

    private func scheduleIdleStop() {
        idleStopTask?.cancel()
        idleStopTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled, let self else { return }
            for p in self.players { p.stop() }
            if self.engine.isRunning { self.engine.stop() }
        }
    }

    private func playCached(_ key: String, build: () -> AVAudioPCMBuffer) {
        guard !isMuted else { return }
        idleStopTask?.cancel()
        ensureStarted()
        guard engine.isRunning else { return }
        let buffer = bufferCache[key] ?? { let b = build(); bufferCache[key] = b; return b }()
        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        scheduleIdleStop()
    }

    func playArm() { playCached("arm") { Self.makeArmBuffer(format: self.format) } }
    func playHolster() { playCached("holster") { Self.makeHolsterBuffer(format: self.format) } }
    func playClick(pitch: Double = 1.0) { playCached(String(format: "click-%.2f", pitch)) { Self.makeClickBuffer(pitch: pitch, format: self.format) } }
    func playZap(pitch: Double = 1.0) { playCached(String(format: "zap-%.2f", pitch)) { Self.makeZapBuffer(pitch: pitch, format: self.format) } }
    func playMiss() { playCached("miss") { Self.makeMissBuffer(format: self.format) } }

    nonisolated static func makeArmBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate, duration = 0.28, count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!; buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }
        var phase = 0.0, seed: UInt32 = 0x1357_9BDF
        for i in 0..<Int(count) {
            let t = Double(i) / sr, p = t / duration
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let click = (Double(seed >> 8) / Double(1 << 23) - 1.0) * exp(-t * 360.0) * 0.45
            let freq = (320.0 + 1_380.0 * pow(p, 1.25)) * (1.0 + 0.07 * sin(2 * .pi * 32.0 * t))
            phase += 2 * .pi * freq / sr
            let tone = tanh(2.2 * sin(phase)) / tanh(2.2)
            let env = min(1.0, t / 0.01) * pow(max(0.0, 1.0 - p), 0.55)
            ch[i] = Float(max(-0.98, min(0.98, tone * env * 0.48 + click)))
        }
        return buffer
    }

    nonisolated static func makeHolsterBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate, duration = 0.20, count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!; buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }
        var phase = 0.0, seed: UInt32 = 0x2468_ACE1
        for i in 0..<Int(count) {
            let t = Double(i) / sr, p = t / duration
            phase += 2 * .pi * (1_240.0 * pow(210.0 / 1_240.0, pow(p, 0.85))) / sr
            let env = min(1.0, t / 0.004) * exp(-t * 15.0)
            let clickT = abs(t - 0.13)
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let latch = clickT < 0.009 ? (Double(seed >> 8) / Double(1 << 23) - 1.0) * exp(-clickT * 340.0) * 0.34 : 0.0
            ch[i] = Float(max(-0.98, min(0.98, sin(phase) * env * 0.40 + latch)))
        }
        return buffer
    }

    nonisolated static func makeClickBuffer(pitch: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate, duration = 0.06, count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!; buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }
        let freq = 700.0 * pitch
        var seed: UInt32 = 0x9E37_79B9
        for i in 0..<Int(count) {
            let t = Double(i) / sr
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let detent = (Double(seed >> 8) / Double(1 << 23) - 1.0) * exp(-t * 480.0) * 0.42
            let ping = (sin(2 * .pi * freq * t) + 0.35 * sin(2 * .pi * freq * 2.0 * t)) * exp(-t * 78.0) * 0.36
            ch[i] = Float(max(-0.98, min(0.98, detent + ping)))
        }
        return buffer
    }

    nonisolated static func makeZapBuffer(pitch: Double, format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate, duration = 0.44, count = Int(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!; buffer.frameLength = AVAudioFrameCount(count)
        guard let ch = buffer.floatChannelData?[0] else { return buffer }
        var exc = [Double](repeating: 0.0, count: count)
        let excLen = min(count, Int(0.085 * sr))
        var ph = 0.0, seed: UInt32 = 0x51A3_7C11
        for k in 0..<excLen {
            let t = Double(k) / sr
            ph += 2.0 * .pi * (380.0 + 1_950.0 * exp(-t * 48.0)) * pitch / sr
            seed = seed &* 1_664_525 &+ 1_013_904_223
            exc[k] = (Double(seed >> 8) / Double(1 << 23) - 1.0) * exp(-t * 320.0) * 0.90 + sin(ph) * exp(-t * 28.0) * 0.85
        }
        var dispersed = exc
        let coeff = 0.79
        for _ in 0..<40 {
            var x1 = 0.0, y1 = 0.0
            for i in 0..<count {
                let x = dispersed[i]
                let y = coeff * x + x1 - coeff * y1
                x1 = x; y1 = y; dispersed[i] = y
            }
        }
        let d1 = Int(0.112 * sr)
        var out = [Double](repeating: 0.0, count: count)
        var lp = 0.0
        for i in 0..<count {
            let t = Double(i) / sr
            var v = dispersed[i] * 0.94 + exc[i] * 0.24
            if i >= d1 { v += out[i - d1] * 0.18 }
            lp = lp + 0.42 * (v - lp)
            let raw = tanh(lp * 1.38)
            let tailDecay = t > 0.18 ? exp(-(t - 0.18) * 11.5) : 1.0
            let endFade = min(1.0, (duration - t) / 0.045)
            out[i] = raw * tailDecay * endFade
            ch[i] = Float(max(-0.96, min(0.96, out[i] * 0.92)))
        }
        return buffer
    }

    nonisolated static func makeMissBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer {
        let sr = format.sampleRate, duration = 0.22, count = AVAudioFrameCount(sr * duration)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!; buffer.frameLength = count
        guard let ch = buffer.floatChannelData?[0] else { return buffer }
        var phase = 0.0, seed: UInt32 = 0x51A3_7C11
        for i in 0..<Int(count) {
            let t = Double(i) / sr
            phase += 2 * .pi * (270.0 * exp(-4.8 * t) + 92.0) / sr
            let pulseA = exp(-t * 36.0) * min(1.0, t / 0.003)
            let t2 = max(0.0, t - 0.085)
            let pulseB = t >= 0.085 ? exp(-t2 * 32.0) * min(1.0, t2 / 0.003) * 0.78 : 0.0
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let grit = (Double(seed >> 8) / Double(1 << 23) - 1.0) * 0.24
            let body = tanh(2.8 * sin(phase)) / tanh(2.8)
            ch[i] = Float(max(-0.98, min(0.98, (body * 0.78 + grit) * (pulseA + pulseB) * 0.56)))
        }
        return buffer
    }
}

// MARK: - ViewModel com Histórico de Lentes Aleatórias (Seeds)

struct LensHistoryEntry: Identifiable {
    let id = UUID()
    let outputURL: URL
    let seed: UInt64
    let seedHex: String
    let mode: LensMode
    let curvature: LensCurvature
    let preview: NSImage?
}

struct LensRaySnapshot {
    let selectedMode: LensMode
    let selectedCurvature: LensCurvature
    let currentOutputURL: URL?
    let currentMode: LensMode?
    let currentCurvature: LensCurvature?
    let savedURL: URL?
    let currentPreview: NSImage?
    let currentSeed: UInt64?
    let currentSeedHex: String?
    let needsZap: Bool
    let statusBanner: String?
}

/// What a key press of Space does in the chamber (contract §7), as in group B (RGB-13).
enum SpaceKeyAction: Equatable { case toggle, swallow, passThrough }

@Observable
@MainActor
final class LensRayViewModel {
    private enum PrefKey {
        static let mode = "lensray.mode"
        static let curvature = "lensray.curvature"
        static let muted = "lensray.muted"
        static let lifetime = "lensray.lifetime"
    }

    /// Where the gun keeps its settings (mode, curvature, mute, the count of lenses made): the app's own defaults, or a
    /// suite of the tests' own.
    let defaults: UserDefaults

    private var isApplyingUndoRedo = false
    private let maxUndoDepth = 15
    private var undoStack: [LensRaySnapshot] = []
    private var redoStack: [LensRaySnapshot] = []

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var selectedMode: LensMode {
        willSet {
            guard !isApplyingUndoRedo, newValue != selectedMode else { return }
            recordUndoSnapshot()
        }
        didSet {
            guard !isApplyingUndoRedo, oldValue != selectedMode else { return }
            defaults.set(selectedMode.rawValue, forKey: PrefKey.mode)
            let pitch: Double = switch selectedMode {
            case .refraction: 1.08
            case .caustic: 0.96
            case .projection: 0.86
            }
            LRSoundEngine.shared.playClick(pitch: pitch)
            DesktopLensGun.shared.refreshHUD()
            if currentOutputURL != nil { needsZap = true }
        }
    }
    var selectedCurvature: LensCurvature {
        willSet {
            guard !isApplyingUndoRedo, newValue != selectedCurvature else { return }
            recordUndoSnapshot()
        }
        didSet {
            guard !isApplyingUndoRedo, oldValue != selectedCurvature else { return }
            defaults.set(selectedCurvature.rawValue, forKey: PrefKey.curvature)
            LRSoundEngine.shared.playClick(pitch: selectedCurvature.sonicPitchMultiplier)
            DesktopLensGun.shared.refreshHUD()
            if currentOutputURL != nil { needsZap = true }
        }
    }
    var isMuted: Bool {
        didSet {
            guard oldValue != isMuted else { return }
            defaults.set(isMuted, forKey: PrefKey.muted)
            LRSoundEngine.shared.isMuted = isMuted
        }
    }

    var sourceURL: URL?
    var originalPreview: NSImage?
    var currentOutputURL: URL?
    var currentMode: LensMode?
    var currentCurvature: LensCurvature?
    var savedURL: URL?
    var currentPreview: NSImage?
    var currentSeed: UInt64?
    var currentSeedHex: String?
    var history: [LensHistoryEntry] = []
    var isZapping: Bool = false
    var needsZap: Bool = false
    var peekingOriginal: Bool = false
    var showChamberFlash: Bool = false
    var flashID = UUID()
    var statusBanner: String?
    var lifetimeLenses: Int

    private var zapGeneration: UInt64 = 0
    private var currentZapTask: Task<Void, Never>?
    private var flashTask: Task<Void, Never>?
    private var spaceMonitor: Any?

    private let sessionFolder: URL = {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("LensRay-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            try? FileManager.default.removeItem(at: dir)
        }
        return dir
    }()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let ud = defaults
        self.lifetimeLenses = ud.integer(forKey: PrefKey.lifetime)
        let savedMode = ud.string(forKey: PrefKey.mode).flatMap(LensMode.init(rawValue:)) ?? .refraction
        let savedCurv = ud.string(forKey: PrefKey.curvature).flatMap(LensCurvature.init(rawValue:)) ?? .dune
        let savedMuted = ud.bool(forKey: PrefKey.muted)
        self.selectedMode = savedMode
        self.selectedCurvature = savedCurv
        self.isMuted = savedMuted
        LRSoundEngine.shared.isMuted = savedMuted
    }

    func installSpaceMonitor() {
        guard spaceMonitor == nil else { return }
        spaceMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            switch Self.spaceKeyAction(
                isPlainSpace: Int(event.keyCode) == kVK_Space
                    && event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
                inMainWindow: NSApp.keyWindow?.canBecomeMain == true && !DesktopLensGun.shared.aiming,
                textHasFocus: NSApp.keyWindow?.firstResponder is NSTextView,
                hasResult: self.currentOutputURL != nil
            ) {
            case .toggle: self.togglePeekOriginal(); return nil
            case .swallow: return nil
            case .passThrough: return event
            }
        }
    }

    var canZap: Bool { sourceURL != nil }

    /// What Space does in the chamber (contract §7): with a result it switches to the original and back; with none
    /// it does nothing, and it never reaches the focused button, which could be the ZAP trigger (RGA2-09, as RGB-13 in
    /// group B). Other windows, modified Space, a focused text field and the aiming Desktop gun keep their own Space.
    static func spaceKeyAction(isPlainSpace: Bool, inMainWindow: Bool, textHasFocus: Bool, hasResult: Bool) -> SpaceKeyAction {
        guard isPlainSpace, inMainWindow, !textHasFocus else { return .passThrough }
        return hasResult ? .toggle : .swallow
    }

    func togglePeekOriginal() {
        guard currentOutputURL != nil else { return }
        peekingOriginal.toggle()
        LRSoundEngine.shared.playClick(pitch: peekingOriginal ? 0.92 : 1.06)
    }

    func selectCurvature(_ c: LensCurvature) {
        selectedCurvature = c
    }

    func selectMode(_ m: LensMode) {
        selectedMode = m
    }

    private func makeSnapshot() -> LensRaySnapshot {
        LensRaySnapshot(
            selectedMode: selectedMode,
            selectedCurvature: selectedCurvature,
            currentOutputURL: currentOutputURL,
            currentMode: currentMode,
            currentCurvature: currentCurvature,
            savedURL: savedURL,
            currentPreview: currentPreview,
            currentSeed: currentSeed,
            currentSeedHex: currentSeedHex,
            needsZap: needsZap,
            statusBanner: statusBanner
        )
    }

    private func recordUndoSnapshot(preserving extraURLs: [URL] = []) {
        pushUndoSnapshot(makeSnapshot(), preserving: extraURLs)
    }

    private func pushUndoSnapshot(_ snapshot: LensRaySnapshot, preserving extraURLs: [URL] = []) {
        undoStack.append(snapshot)
        if undoStack.count > maxUndoDepth {
            undoStack.removeFirst(undoStack.count - maxUndoDepth)
        }
        redoStack.removeAll()
        if !isZapping {
            evictUnreferencedSessionFiles(preserving: extraURLs)
        }
    }

    private func clearUndoHistory() {
        undoStack.removeAll()
        redoStack.removeAll()
    }

    private func referencedSessionFilePaths(preserving extraURLs: [URL] = []) -> Set<String> {
        var paths = Set<String>()
        func add(_ url: URL?) {
            if let url { paths.insert(url.standardizedFileURL.path) }
        }
        add(sourceURL)
        add(currentOutputURL)
        for url in extraURLs { add(url) }
        for item in history { add(item.outputURL) }
        for snap in undoStack { add(snap.currentOutputURL) }
        for snap in redoStack { add(snap.currentOutputURL) }
        return paths
    }

    private func evictUnreferencedSessionFiles(preserving extraURLs: [URL] = []) {
        guard !isZapping else { return }
        let fm = FileManager.default
        let keepPaths = referencedSessionFilePaths(preserving: extraURLs)
        if let items = try? fm.contentsOfDirectory(at: sessionFolder, includingPropertiesForKeys: nil) {
            for item in items where !keepPaths.contains(item.standardizedFileURL.path) {
                try? fm.removeItem(at: item)
            }
        }
    }

    private func applySnapshot(_ snapshot: LensRaySnapshot, actionLabel: String) {
        isApplyingUndoRedo = true
        defer { isApplyingUndoRedo = false }

        selectedMode = snapshot.selectedMode
        selectedCurvature = snapshot.selectedCurvature
        currentOutputURL = snapshot.currentOutputURL
        currentMode = snapshot.currentMode
        currentCurvature = snapshot.currentCurvature
        if let saved = snapshot.savedURL, FileManager.default.fileExists(atPath: saved.path) {
            savedURL = saved
        } else {
            savedURL = nil
        }
        currentPreview = snapshot.currentPreview
            ?? snapshot.currentOutputURL.flatMap { NSImage(contentsOf: $0) }
        currentSeed = snapshot.currentSeed
        currentSeedHex = snapshot.currentSeedHex
        needsZap = snapshot.needsZap
        peekingOriginal = false

        defaults.set(selectedMode.rawValue, forKey: PrefKey.mode)
        defaults.set(selectedCurvature.rawValue, forKey: PrefKey.curvature)
        DesktopLensGun.shared.refreshHUD()

        if currentOutputURL != nil {
            let modeTitle = (currentMode ?? selectedMode).title
            let hex = currentSeedHex.map { " · \($0)" } ?? ""
            statusBanner = "\(actionLabel) · \(modeTitle)\(hex)"
        } else {
            statusBanner = "\(actionLabel) · \(selectedMode.title) · \(selectedCurvature.title)"
        }
    }

    func undo() {
        guard let snapshot = undoStack.popLast() else { return }
        currentZapTask?.cancel()
        currentZapTask = nil
        flashTask?.cancel()
        flashTask = nil
        zapGeneration &+= 1
        isZapping = false
        showChamberFlash = false

        redoStack.append(makeSnapshot())
        if redoStack.count > maxUndoDepth {
            redoStack.removeFirst(redoStack.count - maxUndoDepth)
        }
        applySnapshot(snapshot, actionLabel: String(localized: "Desfeito"))
        evictUnreferencedSessionFiles()
        LRSoundEngine.shared.playClick(pitch: 0.96)
    }

    func redo() {
        guard let snapshot = redoStack.popLast() else { return }
        currentZapTask?.cancel()
        currentZapTask = nil
        flashTask?.cancel()
        flashTask = nil
        zapGeneration &+= 1
        isZapping = false
        showChamberFlash = false

        undoStack.append(makeSnapshot())
        if undoStack.count > maxUndoDepth {
            undoStack.removeFirst(undoStack.count - maxUndoDepth)
        }
        applySnapshot(snapshot, actionLabel: String(localized: "Refeito"))
        evictUnreferencedSessionFiles()
        LRSoundEngine.shared.playClick(pitch: 1.08)
    }

    func loadSourceURL(_ url: URL) {
        guard url.isFileURL,
              let ut = UTType(filenameExtension: url.pathExtension),
              ut.conforms(to: .image) else {
            statusBanner = String(localized: "Ficheiro não é imagem")
            return
        }
        currentZapTask?.cancel()
        currentZapTask = nil
        flashTask?.cancel()
        flashTask = nil
        zapGeneration &+= 1
        isZapping = false
        needsZap = false
        peekingOriginal = false
        showChamberFlash = false

        clearUndoHistory()
        cleanupSessionFolder(keeping: [url])
        sourceURL = url
        originalPreview = Self.makeOrientedPreview(url: url, maxPixels: 1400)
        history = []
        currentOutputURL = nil
        currentMode = nil
        currentCurvature = nil
        savedURL = nil
        currentPreview = nil
        currentSeed = nil
        currentSeedHex = nil
        statusBanner = nil
        LRSoundEngine.shared.playClick(pitch: 1.04)
    }

    func zapCurrent() {
        guard let url = sourceURL else { return }
        currentZapTask?.cancel()
        flashTask?.cancel()
        zapGeneration &+= 1
        let myGen = zapGeneration

        let preZapSnapshot = makeSnapshot()
        isZapping = true
        peekingOriginal = false
        let mode = selectedMode
        let curv = selectedCurvature
        let seed = LensEngine.randomSeed()
        let outDir = sessionFolder

        LRSoundEngine.shared.playZap(pitch: curv.sonicPitchMultiplier)
        flashID = UUID()
        showChamberFlash = true
        flashTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, let self else { return }
            self.showChamberFlash = false
        }

        currentZapTask = Task.detached(priority: .userInitiated) {
            do {
                let res = try LensEngine.zap(url: url, mode: mode, curvature: curv, seed: seed, outputDirectory: outDir)
                let preview = NSImage(contentsOf: res.outputURL)
                let thumb = Self.makeThumbnail(url: res.outputURL, maxPixels: 240)
                await MainActor.run {
                    guard !Task.isCancelled, myGen == self.zapGeneration else {
                        try? FileManager.default.removeItem(at: res.outputURL)
                        return
                    }
                    self.pushUndoSnapshot(preZapSnapshot, preserving: [res.outputURL])
                    let entry = LensHistoryEntry(
                        outputURL: res.outputURL,
                        seed: res.seed,
                        seedHex: res.seedHex,
                        mode: res.mode,
                        curvature: res.curvature,
                        preview: thumb ?? preview
                    )
                    self.history.insert(entry, at: 0)
                    self.currentOutputURL = res.outputURL
                    self.currentMode = res.mode
                    self.currentCurvature = res.curvature
                    self.savedURL = nil
                    self.currentPreview = preview
                    self.currentSeed = res.seed
                    self.currentSeedHex = res.seedHex
                    self.needsZap = false
                    self.peekingOriginal = false
                    self.isZapping = false
                    self.trimHistoryAndEvictTempFiles()
                    self.evictUnreferencedSessionFiles()
                    self.lifetimeLenses += 1
                    self.defaults.set(self.lifetimeLenses, forKey: PrefKey.lifetime)
                    self.statusBanner = "\(res.mode.title) · \(res.seedHex)"
                }
            } catch {
                await MainActor.run {
                    guard !Task.isCancelled, myGen == self.zapGeneration else { return }
                    self.isZapping = false
                    self.evictUnreferencedSessionFiles()
                    self.statusBanner = error.localizedDescription
                }
            }
        }
    }

    private func trimHistoryAndEvictTempFiles() {
        guard !isZapping else { return }
        let sessionPath = sessionFolder.standardizedFileURL.path
        while history.count > 12 {
            let evicted = history.removeLast()
            let p = evicted.outputURL.standardizedFileURL.path
            let protected = referencedSessionFilePaths()
            if p.hasPrefix(sessionPath), !protected.contains(p) {
                try? FileManager.default.removeItem(at: evicted.outputURL)
            }
        }
    }

    nonisolated private static func makeOrientedPreview(url: URL, maxPixels: Int) -> NSImage? {
        if let thumb = makeThumbnail(url: url, maxPixels: maxPixels) {
            return thumb
        }
        if let cg = LensEngine.loadOrientedImage(from: url) {
            return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        }
        return NSImage(contentsOf: url)
    }

    nonisolated private static func makeThumbnail(url: URL, maxPixels: Int) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    func zapDesktopURL(_ url: URL, completion: @escaping @MainActor (Result<LensResult, Error>) -> Void) {
        currentZapTask?.cancel()
        zapGeneration &+= 1
        let myGen = zapGeneration
        let mode = selectedMode
        let curv = selectedCurvature
        let seed = LensEngine.randomSeed()

        currentZapTask = Task.detached(priority: .userInitiated) {
            do {
                // No Desktop/Finder guarda directamente ao lado do original
                let res = try LensEngine.zap(url: url, mode: mode, curvature: curv, seed: seed)
                let orig = Self.makeOrientedPreview(url: url, maxPixels: 1400)
                let out = NSImage(contentsOf: res.outputURL)
                let thumb = Self.makeThumbnail(url: res.outputURL, maxPixels: 240)
                await MainActor.run {
                    if myGen == self.zapGeneration {
                        if self.sourceURL != url {
                            self.clearUndoHistory()
                            self.cleanupSessionFolder(keeping: [url, res.outputURL])
                            self.history = []
                        } else {
                            self.recordUndoSnapshot(preserving: [res.outputURL])
                        }
                        self.sourceURL = url
                        self.originalPreview = orig
                        let entry = LensHistoryEntry(
                            outputURL: res.outputURL,
                            seed: res.seed,
                            seedHex: res.seedHex,
                            mode: res.mode,
                            curvature: res.curvature,
                            preview: thumb ?? out
                        )
                        self.history.insert(entry, at: 0)
                        self.currentOutputURL = res.outputURL
                        self.currentMode = res.mode
                        self.currentCurvature = res.curvature
                        self.savedURL = res.outputURL
                        self.currentPreview = out
                        self.currentSeed = res.seed
                        self.currentSeedHex = res.seedHex
                        self.needsZap = false
                        self.peekingOriginal = false
                        self.isZapping = false
                        self.trimHistoryAndEvictTempFiles()
                        self.evictUnreferencedSessionFiles()
                        self.lifetimeLenses += 1
                        self.defaults.set(self.lifetimeLenses, forKey: PrefKey.lifetime)
                        self.statusBanner = "\(res.mode.title) · \(res.seedHex)"
                    }
                    completion(.success(res))
                }
            } catch {
                await MainActor.run {
                    if myGen == self.zapGeneration {
                        self.isZapping = false
                        self.evictUnreferencedSessionFiles()
                    }
                    completion(.failure(error))
                }
            }
        }
    }

    func selectHistoryItem(_ item: LensHistoryEntry) {
        if currentOutputURL != item.outputURL || currentMode != item.mode || currentCurvature != item.curvature {
            recordUndoSnapshot()
        }
        let sessionPath = sessionFolder.standardizedFileURL.path
        currentOutputURL = item.outputURL
        currentMode = item.mode
        currentCurvature = item.curvature
        savedURL = item.outputURL.standardizedFileURL.path.hasPrefix(sessionPath) ? nil : item.outputURL
        currentPreview = NSImage(contentsOf: item.outputURL) ?? item.preview
        currentSeed = item.seed
        currentSeedHex = item.seedHex
        peekingOriginal = false
        needsZap = (item.mode != selectedMode || item.curvature != selectedCurvature)
        LRSoundEngine.shared.playClick(pitch: 1.06)
        statusBanner = "\(item.mode.title) · \(item.seedHex)"
    }

    func openFilePicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { loadSourceURL(url) }
    }

    func pasteFromClipboard() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           let first = urls.first, first.isFileURL {
            loadSourceURL(first)
            return
        }
        if let img = NSImage(pasteboard: pb), let tiff = img.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
            let tmp = sessionFolder.appendingPathComponent("lensray-clip-\(UUID().uuidString.prefix(8).lowercased()).png")
            if (try? png.write(to: tmp, options: .atomic)) != nil { loadSourceURL(tmp) }
        }
    }

    func copyCurrentToClipboard() {
        guard let url = currentOutputURL, let img = NSImage(contentsOf: url) else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([img])
        LRSoundEngine.shared.playClick(pitch: 1.15)
        statusBanner = String(localized: "Copiado para a área de transferência")
    }

    private func cleanSaveBaseName(for outputURL: URL) -> String {
        guard let src = sourceURL else {
            return outputURL.deletingPathExtension().lastPathComponent
        }
        let base = src.deletingPathExtension().lastPathComponent
        let mode = currentMode ?? selectedMode
        let tag = mode == .refraction ? "lens" : (mode == .caustic ? "caustic" : "magic")
        let hex = (currentSeedHex ?? "").replacingOccurrences(of: "#", with: "").lowercased()
        return hex.isEmpty ? "\(base)-\(tag)" : "\(base)-\(tag)-\(hex)"
    }

    func saveCurrent() {
        if let savedURL {
            NSWorkspace.shared.activateFileViewerSelecting([savedURL])
            return
        }
        guard let url = currentOutputURL else { return }
        if NSEvent.modifierFlags.contains(.option) {
            saveCurrentAs()
            return
        }
        let tmpPath = FileManager.default.temporaryDirectory.standardizedFileURL.path
        guard let src = sourceURL, !src.standardizedFileURL.path.hasPrefix(tmpPath) else {
            saveCurrentAs()
            return
        }
        let folder = src.deletingLastPathComponent()
        let base = cleanSaveBaseName(for: url)
        let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension
        var dest = folder.appendingPathComponent("\(base).\(ext)")
        var n = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = folder.appendingPathComponent("\(base)-\(n).\(ext)")
            n += 1
        }
        do {
            let data = try Data(contentsOf: url)
            try data.write(to: dest, options: .atomic)
            savedURL = dest
            LRSoundEngine.shared.playClick(pitch: 1.12)
            statusBanner = String(localized: "Guardado: \(dest.lastPathComponent)")
        } catch {
            statusBanner = String(localized: "Erro ao guardar: \(error.localizedDescription)")
        }
    }

    func saveCurrentAs() {
        guard let url = currentOutputURL else { return }
        let ext = url.pathExtension.isEmpty ? "jpg" : url.pathExtension
        let panel = NSSavePanel()
        let tmpPath = FileManager.default.temporaryDirectory.standardizedFileURL.path
        if let src = sourceURL, !src.standardizedFileURL.path.hasPrefix(tmpPath) {
            panel.directoryURL = src.deletingLastPathComponent()
        }
        panel.allowedContentTypes = [UTType(filenameExtension: ext) ?? .jpeg]
        panel.nameFieldStringValue = "\(cleanSaveBaseName(for: url)).\(ext)"
        if panel.runModal() == .OK, let dst = panel.url {
            do {
                let data = try Data(contentsOf: url)
                try data.write(to: dst, options: .atomic)
                savedURL = dst
                LRSoundEngine.shared.playClick(pitch: 1.12)
                statusBanner = String(localized: "Guardado: \(dst.lastPathComponent)")
            } catch {
                statusBanner = String(localized: "Erro ao guardar: \(error.localizedDescription)")
            }
        }
    }

    func clearChamber() {
        currentZapTask?.cancel()
        currentZapTask = nil
        flashTask?.cancel()
        flashTask = nil
        zapGeneration &+= 1
        isZapping = false
        needsZap = false
        peekingOriginal = false
        showChamberFlash = false
        clearUndoHistory()
        sourceURL = nil; originalPreview = nil; currentOutputURL = nil; currentMode = nil; currentCurvature = nil
        savedURL = nil; currentPreview = nil; currentSeed = nil; currentSeedHex = nil; history = []; statusBanner = nil
        cleanupSessionFolder()
    }

    func cleanupSessionFolder(keeping keepURLs: [URL] = []) {
        let fm = FileManager.default
        let keepPaths = Set(keepURLs.map { $0.standardizedFileURL.path })
        if let items = try? fm.contentsOfDirectory(at: sessionFolder, includingPropertiesForKeys: nil) {
            for item in items where !keepPaths.contains(item.standardizedFileURL.path) {
                try? fm.removeItem(at: item)
            }
        }
    }
}

// MARK: - View Principal (DIN A6 · 340×480 · 40+260+120+60)

struct LensRayView: View {
    @Bindable var vm: LensRayViewModel
    @State private var isDropTargeted = false
    @State private var showHistoryPopover = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topDeck.overlay(alignment: .bottom) { hairline }
                chamberView.overlay(alignment: .bottom) { hairline }
                controlDeck.overlay(alignment: .bottom) { hairline }
                triggerDeck
            }
            .background(LRTheme.chassisGradient)

            LRMatteGrainOverlay()
            #if DEBUG
            LRDebugGridOverlay()
            #endif
        }
        .frame(width: LRTheme.windowWidth, height: LRTheme.windowHeight)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in handleDrop(providers) }
    }

    private var hairline: some View { Rectangle().fill(LRTheme.hairline).frame(height: 1) }

    // MARK: - Top Strip (40 pt)

    private var topDeck: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().fill(LRTheme.recess).frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(LRTheme.hairlineStrong, lineWidth: 0.75))
                Circle()
                    .fill(vm.isZapping ? LRTheme.rayVermilion : (vm.needsZap ? LRTheme.rayAmber : (vm.currentOutputURL != nil ? LRTheme.plasmaMint : (vm.sourceURL != nil ? LRTheme.rayAmber : LRTheme.inkMuted.opacity(0.45)))))
                    .frame(width: 5.5, height: 5.5)
            }

            Text("LENS RAY")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .tracking(1.0)
                .foregroundColor(LRTheme.ink)
                .lineLimit(1)

            Spacer(minLength: 4)

            Button { DesktopLensGun.shared.toggle() } label: {
                HStack(spacing: 3) {
                    Image(systemName: "scope").font(.system(size: 9.5, weight: .semibold))
                    Text("PISTOLA").font(.system(size: 9, weight: .semibold, design: .monospaced))
                }
                .frame(width: 58)
            }
            .buttonStyle(LRKeycapButtonStyle(isActive: DesktopLensGun.shared.aiming, isCompact: true))
            .help("Disparar directamente sobre imagens no Desktop e Finder (⌥⌘L)")

            Button {
                vm.isMuted.toggle()
                if !vm.isMuted { LRSoundEngine.shared.playClick(pitch: 1.0) }
            } label: {
                Image(systemName: vm.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10))
                    .frame(width: 14)
            }
            .buttonStyle(LRKeycapButtonStyle(isCompact: true))
            .help(vm.isMuted ? "Ligar som do raio" : "Silenciar som do raio")
        }
        .padding(.horizontal, LRTheme.margin)
        .frame(height: 40)
    }

    // MARK: - Chamber (260 pt)

    private var chamberView: some View {
        ZStack {
            LRTheme.chamberGradient

            if vm.sourceURL == nil && vm.currentPreview == nil {
                emptyChamber.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                artworkStage
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(LRTheme.rayAmber, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(10)
                    .allowsHitTesting(false)
            }

            if vm.showChamberFlash {
                LRChamberFlash().id(vm.flashID).allowsHitTesting(false)
            }
        }
        .frame(height: 260)
    }

    private var emptyChamber: some View {
        VStack(spacing: 14) {
            // Mira de lente freeform (curvas ópticas concêntricas descentradas)
            ZStack {
                Circle()
                    .strokeBorder(isDropTargeted ? LRTheme.rayAmber : LRTheme.hairlineStrong, lineWidth: 1)
                    .frame(width: 80, height: 80)
                Ellipse()
                    .strokeBorder(LRTheme.hairlineStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .frame(width: 58, height: 42)
                    .rotationEffect(.degrees(-24))
                    .offset(x: -4, y: 3)
                Ellipse()
                    .strokeBorder(isDropTargeted ? LRTheme.rayVermilion : LRTheme.inkMuted.opacity(0.55), lineWidth: 1)
                    .frame(width: 34, height: 50)
                    .rotationEffect(.degrees(18))
                    .offset(x: 6, y: -3)
                Circle()
                    .fill(isDropTargeted ? LRTheme.rayVermilion : LRTheme.inkMuted.opacity(0.55))
                    .frame(width: 6, height: 6)
            }
            .frame(width: 84, height: 84)
            .scaleEffect(isDropTargeted ? 1.06 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: isDropTargeted)

            Text(vm.selectedMode.shortSpec)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(LRTheme.inkMuted)
                .frame(height: 14)

            HStack(spacing: 8) {
                Button { DesktopLensGun.shared.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "scope").font(.system(size: 9.5, weight: .semibold))
                        Text("Pistola (⌥⌘L)")
                    }
                }
                .buttonStyle(LRKeycapButtonStyle(isActive: DesktopLensGun.shared.aiming, isCompact: true))

                Button("Escolher…") { vm.openFilePicker() }
                    .buttonStyle(LRKeycapButtonStyle(isCompact: true))

                Button("Colar (⌘V)") { vm.pasteFromClipboard() }
                    .buttonStyle(LRKeycapButtonStyle(isCompact: true))
            }
        }
        .padding(.horizontal, LRTheme.margin)
    }

    private var artworkStage: some View {
        VStack(spacing: 0) {
            ZStack {
                let shown = vm.peekingOriginal ? vm.originalPreview : (vm.currentPreview ?? vm.originalPreview)
                if let img = shown {
                    let imgView = Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(LRTheme.hairlineStrong, lineWidth: 0.75))
                        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                        .padding(14)

                    if let outURL = vm.currentOutputURL, !vm.peekingOriginal {
                        imgView.draggable(outURL)
                    } else {
                        imgView
                    }
                }

                VStack {
                    HStack {
                        let badgeText: String = {
                            if vm.currentOutputURL == nil || vm.peekingOriginal { return String(localized: "ORIGINAL") }
                            let code = (vm.currentMode ?? vm.selectedMode).code
                            if let seedHex = vm.currentSeedHex { return "\(code) · \(seedHex)" }
                            return code
                        }()
                        Text(badgeText)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Color.black.opacity(0.68)))
                        Spacer()
                        if vm.needsZap && !vm.peekingOriginal {
                            Text("ALTERADO → ZAP")
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 7).padding(.vertical, 4)
                                .background(Capsule().fill(LRTheme.rayAmber))
                        }
                    }
                    Spacer()
                }
                .padding(22)
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 5) {
                Text(vm.sourceURL?.lastPathComponent ?? "")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(LRTheme.inkSoft)
                    .lineLimit(1).truncationMode(.middle)

                Spacer(minLength: 4)

                Button { showHistoryPopover.toggle() } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .buttonStyle(LRKeycapButtonStyle(isActive: showHistoryPopover, isCompact: true))
                .disabled(vm.history.count <= 1)
                .help("Histórico de disparos (\(vm.history.count))")
                .popover(isPresented: $showHistoryPopover, arrowEdge: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("HISTÓRICO · \(vm.history.count) SEEDS")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundColor(LRTheme.inkMuted)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(vm.history) { item in
                                    let isCurrent = (item.outputURL == vm.currentOutputURL)
                                    Button {
                                        vm.selectHistoryItem(item)
                                        showHistoryPopover = false
                                    } label: {
                                        ZStack(alignment: .bottom) {
                                            if let p = item.preview {
                                                Image(nsImage: p).resizable().aspectRatio(contentMode: .fill)
                                                    .frame(width: 48, height: 48)
                                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                            }
                                            Text(item.seedHex)
                                                .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 3)
                                                .background(Color.black.opacity(0.72))
                                        }
                                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(isCurrent ? LRTheme.rayVermilion : LRTheme.hairlineStrong, lineWidth: isCurrent ? 1.8 : 0.75))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .frame(maxWidth: 280)
                    }
                    .padding(10)
                }

                Button { vm.togglePeekOriginal() } label: {
                    Text(vm.peekingOriginal ? "LENTE" : "ORIG").font(.system(size: 9, weight: .semibold, design: .monospaced))
                }
                .buttonStyle(LRKeycapButtonStyle(isActive: vm.peekingOriginal, isCompact: true))
                .disabled(vm.currentOutputURL == nil)
                .help("Comparar com original (Espaço)")

                Button { vm.copyCurrentToClipboard() } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(LRKeycapButtonStyle(isCompact: true))
                    .disabled(vm.currentOutputURL == nil).help("Copiar imagem (⌘C)")

                Button { vm.saveCurrent() } label: {
                    Image(systemName: vm.savedURL != nil ? "checkmark.circle.fill" : "square.and.arrow.down")
                        .foregroundColor(vm.savedURL != nil ? LRTheme.plasmaMint : nil)
                }
                .buttonStyle(LRKeycapButtonStyle(isCompact: true))
                .disabled(vm.currentOutputURL == nil)
                .help(vm.savedURL != nil ? "Guardado · clica para mostrar no Finder" : "Guardar ao lado da original (⌘S) · ⌥-clique Guardar como…")

                Button { vm.clearChamber() } label: { Image(systemName: "xmark") }
                    .buttonStyle(LRKeycapButtonStyle(isCompact: true))
                    .help("Limpar câmara (⌘⌫)")
            }
            .padding(.horizontal, LRTheme.margin)
            .frame(height: 40)
            .background(LRTheme.chassis.opacity(0.65))
            .overlay(alignment: .top) { hairline }
        }
    }

    // MARK: - Control Bay (120 pt · alinhamento ao píxel do Arsenal)

    private var controlDeck: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: 14)

            // Row 1 (y = 314...346, 32 pt): 01 REFRACÇÃO | 02 CÁUSTICA | 03 PROJECÇÃO
            HStack(spacing: 8) {
                ForEach(LensMode.allCases) { mode in
                    let isSelected = vm.selectedMode == mode
                    Button { vm.selectMode(mode) } label: {
                        HStack(spacing: 4) {
                            Text(mode.code)
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .foregroundColor(isSelected ? .white : LRTheme.inkMuted)
                                .padding(.horizontal, 3.5).padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(isSelected ? LRTheme.rayVermilion : LRTheme.recess))
                            Text(mode.title.uppercased())
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .tracking(0.25)
                                .foregroundColor(isSelected ? LRTheme.ink : LRTheme.inkSoft)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isSelected ? LRTheme.card : LRTheme.recess.opacity(0.7)))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(isSelected ? LRTheme.ink : LRTheme.hairlineStrong, lineWidth: isSelected ? 1.15 : 0.75))
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer().frame(height: 16)

            // Row 2 (y = 362...406, 44 pt): ONDA | DUNA | CRISTAL
            HStack(spacing: 12) {
                ForEach(LensCurvature.allCases) { curv in
                    let isSelected = vm.selectedCurvature == curv
                    Button { vm.selectCurvature(curv) } label: {
                        VStack(spacing: 2) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(isSelected ? LRTheme.rayVermilion : LRTheme.hairlineStrong)
                                    .frame(width: 5, height: 5)
                                Text(curv.title)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .tracking(0.6)
                                    .foregroundColor(isSelected ? LRTheme.ink : LRTheme.inkSoft)
                            }
                            Text(curv.subtitle)
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundColor(LRTheme.inkMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isSelected ? LRTheme.card : LRTheme.recess.opacity(0.85)))
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(isSelected ? LRTheme.ink : LRTheme.hairlineStrong, lineWidth: isSelected ? 1.25 : 0.75))
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer().frame(height: 14)
        }
        .padding(.horizontal, LRTheme.margin)
        .frame(height: 120)
    }

    // MARK: - Trigger Deck (60 pt)

    private var triggerDeck: some View {
        HStack(spacing: LRTheme.gutter) {
            VStack(alignment: .leading, spacing: 2) {
                let headerText: String = vm.needsZap
                    ? String(localized: "PARÂMETROS ALTERADOS")
                    : (vm.sourceURL != nil && vm.currentOutputURL == nil
                        ? String(localized: "ARMADO")
                        : (vm.statusBanner != nil ? String(localized: "ÓPTICA") : String(localized: "LENTES")))
                let bodyText: String = vm.needsZap
                    ? String(localized: "Carrega ZAP (⌘↩)")
                    : (vm.statusBanner ?? (vm.sourceURL != nil && vm.currentOutputURL == nil
                        ? String(localized: "Original · carrega ZAP")
                        : (vm.lifetimeLenses == 0 ? String(localized: "Pronto") : String(localized: "\(vm.lifetimeLenses) geradas"))))
                Text(headerText)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(vm.needsZap ? LRTheme.rayAmber : LRTheme.inkMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(bodyText)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(LRTheme.ink)
                    .lineLimit(1).truncationMode(.tail)
            }
            .frame(width: LRTheme.twoColWidth, alignment: .leading)

            Button {
                vm.zapCurrent()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: vm.isZapping ? "sparkles" : "bolt.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(vm.isZapping ? "A DOBRAR…" : ((vm.currentOutputURL == nil || vm.needsZap) ? "ZAP!" : "NOVA LENTE"))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(LRZapTriggerButtonStyle())
            .frame(width: LRTheme.twoColWidth)
            .disabled(!vm.canZap)
            .keyboardShortcut(.return, modifiers: .command)
            .help(vm.needsZap ? "Parâmetros alterados · carrega ZAP para aplicar (⌘↩)" : "Gerar nova lente aleatória (⌘↩)")
        }
        .padding(.horizontal, LRTheme.margin)
        .frame(height: 60)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var url: URL?
                if let data = item as? Data { url = URL(dataRepresentation: data, relativeTo: nil) }
                else if let u = item as? URL { url = u }
                if let url { Task { @MainActor in vm.loadSourceURL(url) } }
            }
            return true
        }
        return false
    }
}

private struct LRChamberFlash: View {
    @State private var opacity: Double = 0.36
    var body: some View {
        Rectangle().fill(Color.white.opacity(0.45)).opacity(opacity)
            .onAppear { withAnimation(.easeOut(duration: 0.22)) { opacity = 0 } }
    }
}

// MARK: - App Entrypoint

@main
struct LensRayApp: App {
    @NSApplicationDelegateAdaptor(LensRayDelegate.self) private var delegate
    @State private var vm = LensRayViewModel()

    var body: some Scene {
        Window("Lens Ray", id: "main") {
            LensRayView(vm: vm)
                .onAppear {
                    DesktopLensGun.shared.viewModel = vm
                    DesktopLensGun.shared.registerHotKey()
                    vm.installSpaceMonitor()
                    LRDockIcon.showOpen()
                    delegate.onOpenURLs = { [weak vm] urls in
                        if let first = urls.first {
                            vm?.loadSourceURL(first)
                        }
                    }
                    if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
                        LensRayDelegate.styleChamber(window)
                    }
                }
                .onOpenURL { url in
                    vm.loadSourceURL(url)
                }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: LRTheme.windowWidth, height: LRTheme.windowHeight)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Escolher Imagem…") { vm.openFilePicker() }
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button(vm.savedURL != nil ? "Mostrar no Finder" : "Guardar ao Lado da Original") { vm.saveCurrent() }
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(vm.currentOutputURL == nil)
                Button("Guardar Como…") { vm.saveCurrentAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .disabled(vm.currentOutputURL == nil)
                Divider()
                Button("Limpar Câmara") { vm.clearChamber() }
                    .keyboardShortcut(.delete, modifiers: .command)
                    .disabled(vm.sourceURL == nil)
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Desfazer") {
                    if let tv = NSApp.keyWindow?.firstResponder as? NSTextView, tv.isEditable {
                        NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    } else if NSApp.keyWindow?.attachedSheet == nil && !(NSApp.keyWindow is NSPanel) {
                        if vm.canUndo { vm.undo() }
                    }
                }
                .keyboardShortcut("z", modifiers: .command)

                Button("Refazer") {
                    if let tv = NSApp.keyWindow?.firstResponder as? NSTextView, tv.isEditable {
                        NSApp.sendAction(Selector(("redo:")), to: nil, from: nil)
                    } else if NSApp.keyWindow?.attachedSheet == nil && !(NSApp.keyWindow is NSPanel) {
                        if vm.canRedo { vm.redo() }
                    }
                }
                .keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .pasteboard) {
                Button("Colar Imagem") { vm.pasteFromClipboard() }
                    .keyboardShortcut("v", modifiers: .command)
                Button("Copiar Lente") { vm.copyCurrentToClipboard() }
                    .keyboardShortcut("c", modifiers: .command)
                    .disabled(vm.currentOutputURL == nil)
            }
            CommandMenu("Pistola") {
                Button(DesktopLensGun.shared.aiming ? "Pousar Pistola" : "Pegar na Pistola") {
                    DesktopLensGun.shared.toggle()
                }
                .keyboardShortcut("l", modifiers: [.option, .command])
                Divider()
                ForEach(LensCurvature.allCases) { curv in
                    Button("\(curv.title) · \(curv.subtitle)") { vm.selectCurvature(curv) }
                }
            }
            #if DEBUG
            CommandMenu("Dev") {
                Button(LRGridDebug.shared.isVisible ? "Esconder Grelha" : "Mostrar Grelha") {
                    LRGridDebug.shared.isVisible.toggle()
                }
                .keyboardShortcut("g", modifiers: [.option, .command])
            }
            #endif
        }
    }
}

final class LensRayDelegate: NSObject, NSApplicationDelegate {
    /// The chamber's look: the title hidden, the chassis colour, the content below the title bar, and the window dragged by
    /// its background. (The transparent bar asked for here SwiftUI turns back off a moment later, on the scene's window, as
    /// it always has.) By now SwiftUI has put the window at its saved frame, with the full-size content style. Taking that
    /// style away keeps the content rectangle, so AppKit grows the window by the title bar (512 → 544 pt), and the
    /// `.contentSize` scene then trims it from the bottom: the window rose 32 pt on every launch, until it reached the menu
    /// bar (RGA3-02). The frame goes back to what it was, so the window opens where it was left, at the same size and with
    /// the content where it always was.
    @MainActor
    static func styleChamber(_ win: NSWindow) {
        let frame = win.frame
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.styleMask.remove(.fullSizeContentView)
        win.setFrame(frame, display: true)
        win.backgroundColor = LRTheme.nsChassis
        win.isMovableByWindowBackground = true
    }

    private var pendingURLs: [URL] = []
    var onOpenURLs: (([URL]) -> Void)? {
        didSet {
            guard let handler = onOpenURLs, !pendingURLs.isEmpty else { return }
            let queued = pendingURLs
            pendingURLs = []
            handler(queued)
        }
    }
    func applicationDidFinishLaunching(_ notification: Notification) { NSApp.setActivationPolicy(.regular) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func application(_ application: NSApplication, open urls: [URL]) {
        if let handler = onOpenURLs { handler(urls) } else { pendingURLs.append(contentsOf: urls) }
    }
}
