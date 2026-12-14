//
//  AudioEngine.swift
//  Motherload
//
//  All sound is synthesised at runtime with AVAudioEngine — no audio assets.
//  Loops (drill, thruster) are short seamless PCM buffers scheduled on
//  repeating players; one-shots are rendered once and cached.
//

import Foundation
import AVFoundation
import Combine

enum Sound: Hashable {
    case oreCollect
    case explosion
    case refuel
    case repair
    case purchase
    case sale
    case upgrade
    case transmission
    case victory
    case lowFuel
    case land
    case bossHit
    case gasBurst
    case lavaHiss
    case drillHit
}

enum LoopSound: Hashable, CaseIterable {
    case drill
    case thruster
}

final class AudioEngine: ObservableObject {

    static let shared = AudioEngine()

    @Published var isMuted: Bool = false {
        didSet { applyMute() }
    }

    private let engine = AVAudioEngine()
    private let sampleRate: Double = 44_100
    private var loopPlayers: [LoopSound: AVAudioPlayerNode] = [:]
    private var loopBuffers: [LoopSound: AVAudioPCMBuffer] = [:]
    private var activeLoops: Set<LoopSound> = []
    private var fxPlayers: [AVAudioPlayerNode] = []
    private var fxBuffers: [Sound: AVAudioPCMBuffer] = [:]
    private var fxCursor = 0
    private var format: AVAudioFormat
    private var isRunning = false

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        buildBuffers()
        configureSession()
        configureEngine()
    }

    // MARK: - Setup

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            #if DEBUG
            print("Motherload: audio session unavailable — \(error)")
            #endif
        }
    }

    private func configureEngine() {
        for loop in [LoopSound.drill, LoopSound.thruster] {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            player.volume = 0
            loopPlayers[loop] = player
        }
        for _ in 0..<5 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            player.volume = 0.85
            fxPlayers.append(player)
        }
        engine.prepare()
        startEngine()
    }

    private func startEngine() {
        guard !isRunning else { return }
        do {
            try engine.start()
            isRunning = true
            for player in loopPlayers.values {
                scheduleLoop(on: player)
                player.play()
            }
            for player in fxPlayers { player.play() }
        } catch {
            isRunning = false
            #if DEBUG
            print("Motherload: audio engine failed to start — \(error)")
            #endif
        }
    }

    private func scheduleLoop(on player: AVAudioPlayerNode) {
        guard let loop = loopPlayers.first(where: { $0.value === player })?.key,
              let buffer = loopBuffers[loop] else { return }
        player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
    }

    private func applyMute() {
        if isMuted {
            for player in loopPlayers.values { player.volume = 0 }
            engine.mainMixerNode.outputVolume = 0
        } else {
            engine.mainMixerNode.outputVolume = 1
            for (loop, player) in loopPlayers {
                player.volume = activeLoops.contains(loop) ? loopVolume(loop) : 0
            }
        }
    }

    private func loopVolume(_ loop: LoopSound) -> Float {
        switch loop {
        case .drill: return 0.32
        case .thruster: return 0.28
        }
    }

    // MARK: - Public control

    func play(_ sound: Sound, volume: Float = 0.8) {
        guard !isMuted else { return }
        startEngine()
        guard isRunning, let buffer = fxBuffers[sound], !fxPlayers.isEmpty else { return }
        let player = fxPlayers[fxCursor % fxPlayers.count]
        fxCursor &+= 1
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    func startLoop(_ loop: LoopSound, volume: Float? = nil) {
        startEngine()
        activeLoops.insert(loop)
        guard let player = loopPlayers[loop] else { return }
        if !player.isPlaying { player.play() }
        player.volume = isMuted ? 0 : (volume ?? loopVolume(loop))
    }

    func stopLoop(_ loop: LoopSound) {
        activeLoops.remove(loop)
        loopPlayers[loop]?.volume = 0
    }

    func setLoopActive(_ loop: LoopSound, _ active: Bool) {
        if active { startLoop(loop) } else { stopLoop(loop) }
    }

    func stopAllLoops() {
        for loop in LoopSound.allCases { stopLoop(loop) }
    }

    func handleBackgrounding() {
        stopAllLoops()
        if engine.isRunning { engine.pause() }
        isRunning = false
    }

    func handleForegrounding() {
        startEngine()
    }

    // MARK: - Buffer synthesis

    private func buildBuffers() {
        let loopLength = 0.5
        loopBuffers[.drill] = makeBuffer(duration: loopLength) { t in
            let chug = 0.55 + 0.45 * sin(2 * .pi * 8 * t)
            let tone = sin(2 * .pi * 84 * t) * 0.45
            let growl = sin(2 * .pi * 168 * t) * 0.18
            let grit = AudioEngine.noise(t, seed: 12.34) * 0.32
            return Float((tone + growl + grit) * chug * 0.55)
        }

        loopBuffers[.thruster] = makeBuffer(duration: loopLength) { t in
            let air = AudioEngine.noise(t, seed: 7.71) * 0.5
            let rumble = sin(2 * .pi * 58 * t) * 0.35
            let whine = sin(2 * .pi * 232 * t) * 0.10
            let swell = 0.7 + 0.3 * sin(2 * .pi * 4 * t)
            return Float((air + rumble + whine) * swell * 0.5)
        }

        fxBuffers[.oreCollect] = makeBuffer(duration: 0.26) { t in
            let p = t / 0.26
            let freq = 520 + 900 * p
            let env = pow(1 - p, 2)
            return Float(sin(2 * .pi * freq * t) * env * 0.55)
        }

        fxBuffers[.explosion] = makeBuffer(duration: 0.9) { t in
            let p = t / 0.9
            let env = pow(1 - p, 3)
            let rumble = sin(2 * .pi * (70 - 30 * p) * t) * 0.7
            let crack = AudioEngine.noise(t, seed: 3.19) * 0.9
            return Float((rumble + crack) * env * 0.8)
        }

        fxBuffers[.refuel] = makeBuffer(duration: 1.0) { t in
            let p = t / 1.0
            let bubbles = sin(2 * .pi * (300 + 240 * p) * t) * 0.35
            let wobble = 0.6 + 0.4 * sin(2 * .pi * 14 * t)
            let env = min(1, p * 8) * pow(1 - p, 1.4)
            return Float(bubbles * wobble * env)
        }

        fxBuffers[.repair] = makeBuffer(duration: 0.6) { t in
            let p = t / 0.6
            let buzz = AudioEngine.square(2 * .pi * 120 * t) * 0.22
            let tick = AudioEngine.noise(t, seed: 2.02) * 0.25
            let env = min(1, p * 10) * pow(1 - p, 2)
            return Float((buzz + tick) * env)
        }

        fxBuffers[.purchase] = makeBuffer(duration: 0.3) { t in
            let p = t / 0.3
            let freq: Double = p < 0.5 ? 880 : 1_320
            let env = pow(1 - p, 2)
            return Float(sin(2 * .pi * freq * t) * env * 0.5)
        }

        fxBuffers[.sale] = makeBuffer(duration: 0.55) { t in
            let p = t / 0.55
            let chime = sin(2 * .pi * 1_040 * t) * 0.4 + sin(2 * .pi * 1_560 * t) * 0.25
            let clatter = AudioEngine.noise(t, seed: 9.4) * Double(pow(1 - p, 6)) * 0.5
            let env = pow(1 - p, 1.6)
            return Float(chime * env + clatter)
        }

        fxBuffers[.upgrade] = makeBuffer(duration: 0.7) { t in
            let notes: [Double] = [523, 659, 784, 1_046]
            let step = min(3, Int(t / 0.15))
            let local = t - Double(step) * 0.15
            let env = max(0, 1 - local / 0.3)
            return Float(sin(2 * .pi * notes[step] * t) * env * 0.35)
        }

        fxBuffers[.transmission] = makeBuffer(duration: 0.85) { t in
            let p = t / 0.85
            let carrier = sin(2 * .pi * (900 + 60 * sin(2 * .pi * 9 * t)) * t)
            let staticNoise = AudioEngine.noise(t, seed: 5.55) * 0.22
            let gate = (sin(2 * .pi * 11 * t) > -0.2) ? 1.0 : 0.35
            let env = min(1, p * 6) * pow(1 - p, 1.2)
            return Float((carrier * 0.25 + staticNoise) * gate * env)
        }

        fxBuffers[.victory] = makeBuffer(duration: 1.6) { t in
            let notes: [Double] = [523, 659, 784, 1_046, 1_318]
            let step = min(4, Int(t / 0.22))
            let local = t - Double(step) * 0.22
            let env = max(0, 1 - local / 0.5)
            let chord = sin(2 * .pi * notes[step] * t) * 0.3
                + sin(2 * .pi * notes[step] * 2 * t) * 0.12
            return Float(chord * env)
        }

        fxBuffers[.lowFuel] = makeBuffer(duration: 0.62) { t in
            let beepPhase = t.truncatingRemainder(dividingBy: 0.31)
            let env = beepPhase < 0.14 ? (1 - beepPhase / 0.14) : 0
            return Float(AudioEngine.square(2 * .pi * 1_120 * t) * env * 0.3)
        }

        fxBuffers[.land] = makeBuffer(duration: 0.35) { t in
            let p = t / 0.35
            let thud = sin(2 * .pi * (120 - 60 * p) * t) * 0.6
            let env = pow(1 - p, 3)
            return Float(thud * env)
        }

        fxBuffers[.bossHit] = makeBuffer(duration: 0.4) { t in
            let p = t / 0.4
            let body = sin(2 * .pi * (180 - 120 * p) * t) * 0.5
            let noise = AudioEngine.noise(t, seed: 4.44) * 0.45
            return Float((body + noise) * pow(1 - p, 2.4))
        }

        fxBuffers[.gasBurst] = makeBuffer(duration: 0.7) { t in
            let p = t / 0.7
            let hiss = AudioEngine.noise(t, seed: 6.66) * 0.55
            let env = min(1, p * 12) * pow(1 - p, 2.2)
            return Float(hiss * env)
        }

        fxBuffers[.lavaHiss] = makeBuffer(duration: 0.9) { t in
            let p = t / 0.9
            let sizzle = AudioEngine.noise(t, seed: 8.8) * 0.35
            let lowEnd = sin(2 * .pi * 95 * t) * 0.2
            return Float((sizzle + lowEnd) * pow(1 - p, 1.8))
        }

        fxBuffers[.drillHit] = makeBuffer(duration: 0.12) { t in
            let p = t / 0.12
            let click = AudioEngine.noise(t, seed: 1.11) * 0.3
                + sin(2 * .pi * 260 * t) * 0.25
            return Float(click * pow(1 - p, 3))
        }
    }

    private func makeBuffer(duration: Double, generator: (Double) -> Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(max(1, Int(duration * sampleRate)))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for frame in 0..<Int(frames) {
            let t = Double(frame) / sampleRate
            let value = generator(t)
            channel[frame] = max(-1, min(1, value))
        }
        return buffer
    }

    /// Cheap deterministic pseudo-noise, so every rendered buffer sounds identical.
    private static func noise(_ t: Double, seed: Double) -> Double {
        let x = sin((t * 12_989.8 + seed * 78.233))
        return x * sin((t * 78.233 + seed) * 43_758.5453)
    }

    private static func square(_ phase: Double) -> Double {
        sin(phase) >= 0 ? 1 : -1
    }
}


