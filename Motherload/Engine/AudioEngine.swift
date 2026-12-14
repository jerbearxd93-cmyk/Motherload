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
        let drillDuration: Double = 0.5
        loopBuffers[.drill] = makeBuffer(duration: drillDuration) { t in
            let chug: Double = 0.55 + 0.45 * sin(2.0 * Double.pi * 8.0 * t)
            let tone: Double = sin(2.0 * Double.pi * 84.0 * t) * 0.45
            let growl: Double = sin(2.0 * Double.pi * 168.0 * t) * 0.18
            let grit: Double = AudioEngine.noise(t, seed: 12.34) * 0.32
            return Float((tone + growl + grit) * chug * 0.55)
        }

        let thrusterDuration: Double = 0.5
        loopBuffers[.thruster] = makeBuffer(duration: thrusterDuration) { t in
            let air: Double = AudioEngine.noise(t, seed: 7.71) * 0.5
            let rumble: Double = sin(2.0 * Double.pi * 58.0 * t) * 0.35
            let whine: Double = sin(2.0 * Double.pi * 232.0 * t) * 0.10
            let swell: Double = 0.7 + 0.3 * sin(2.0 * Double.pi * 4.0 * t)
            return Float((air + rumble + whine) * swell * 0.5)
        }

        let oreCollectDuration: Double = 0.26
        fxBuffers[.oreCollect] = makeBuffer(duration: oreCollectDuration) { t in
            let progress: Double = t / oreCollectDuration
            let frequency: Double = 520.0 + 900.0 * progress
            let envelope: Double = pow(1.0 - progress, 2.0)
            return Float(sin(2.0 * Double.pi * frequency * t) * envelope * 0.55)
        }

        let explosionDuration: Double = 0.9
        fxBuffers[.explosion] = makeBuffer(duration: explosionDuration) { t in
            let progress: Double = t / explosionDuration
            let envelope: Double = pow(1.0 - progress, 3.0)
            let rumbleFrequency: Double = 70.0 - 30.0 * progress
            let rumble: Double = sin(2.0 * Double.pi * rumbleFrequency * t) * 0.7
            let crack: Double = AudioEngine.noise(t, seed: 3.19) * 0.9
            return Float((rumble + crack) * envelope * 0.8)
        }

        let refuelDuration: Double = 1.0
        fxBuffers[.refuel] = makeBuffer(duration: refuelDuration) { t in
            let progress: Double = t / refuelDuration
            let frequency: Double = 300.0 + 240.0 * progress
            let bubbles: Double = sin(2.0 * Double.pi * frequency * t) * 0.35
            let wobble: Double = 0.6 + 0.4 * sin(2.0 * Double.pi * 14.0 * t)
            let attack: Double = min(1.0, progress * 8.0)
            let envelope: Double = attack * pow(1.0 - progress, 1.4)
            return Float(bubbles * wobble * envelope)
        }

        let repairDuration: Double = 0.6
        fxBuffers[.repair] = makeBuffer(duration: repairDuration) { t in
            let progress: Double = t / repairDuration
            let buzz: Double = AudioEngine.square(2.0 * Double.pi * 120.0 * t) * 0.22
            let tick: Double = AudioEngine.noise(t, seed: 2.02) * 0.25
            let attack: Double = min(1.0, progress * 10.0)
            let envelope: Double = attack * pow(1.0 - progress, 2.0)
            return Float((buzz + tick) * envelope)
        }

        let saleDuration: Double = 0.55
        fxBuffers[.sale] = makeBuffer(duration: saleDuration) { t in
            let progress: Double = t / saleDuration
            let highChime: Double = sin(2.0 * Double.pi * 1_040.0 * t) * 0.4
            let lowChime: Double = sin(2.0 * Double.pi * 1_560.0 * t) * 0.25
            let clatter: Double = AudioEngine.noise(t, seed: 9.4) * pow(1.0 - progress, 6.0) * 0.5
            let envelope: Double = pow(1.0 - progress, 1.6)
            return Float((highChime + lowChime) * envelope + clatter)
        }

        let purchaseDuration: Double = 0.3
        fxBuffers[.purchase] = makeBuffer(duration: purchaseDuration) { t in
            let progress: Double = t / purchaseDuration
            let frequency: Double = progress < 0.5 ? 880.0 : 1_320.0
            let envelope: Double = pow(1.0 - progress, 2.0)
            return Float(sin(2.0 * Double.pi * frequency * t) * envelope * 0.5)
        }

        let upgradeDuration: Double = 0.7
        fxBuffers[.upgrade] = makeBuffer(duration: upgradeDuration) { t in
            let notes: [Double] = [523.0, 659.0, 784.0, 1_046.0]
            let step: Int = min(3, Int(t / 0.15))
            let local: Double = t - Double(step) * 0.15
            let envelope: Double = max(0.0, 1.0 - local / 0.3)
            let note: Double = notes[step]
            return Float(sin(2.0 * Double.pi * note * t) * envelope * 0.35)
        }

        let transmissionDuration: Double = 0.85
        fxBuffers[.transmission] = makeBuffer(duration: transmissionDuration) { t in
            // Split into plain sub-expressions: as one long expression the
            // type checker gives up on this file under whole-module -O.
            let progress: Double = t / transmissionDuration
            let warble: Double = sin(2.0 * Double.pi * 9.0 * t)
            let carrierFrequency: Double = 900.0 + 60.0 * warble
            let carrier: Double = sin(2.0 * Double.pi * carrierFrequency * t)
            let staticNoise: Double = AudioEngine.noise(t, seed: 5.55) * 0.22
            let gateWave: Double = sin(2.0 * Double.pi * 11.0 * t)
            let gate: Double = gateWave > -0.2 ? 1.0 : 0.35
            let attack: Double = min(1.0, progress * 6.0)
            let decay: Double = pow(1.0 - progress, 1.2)
            let envelope: Double = attack * decay
            let mixed: Double = (carrier * 0.25 + staticNoise) * gate * envelope
            return Float(mixed)
        }

        let victoryDuration: Double = 1.6
        fxBuffers[.victory] = makeBuffer(duration: victoryDuration) { t in
            let notes: [Double] = [523.0, 659.0, 784.0, 1_046.0, 1_318.0]
            let step: Int = min(4, Int(t / 0.22))
            let local: Double = t - Double(step) * 0.22
            let envelope: Double = max(0.0, 1.0 - local / 0.5)
            let note: Double = notes[step]
            let fundamental: Double = sin(2.0 * Double.pi * note * t) * 0.3
            let overtone: Double = sin(2.0 * Double.pi * note * 2.0 * t) * 0.12
            return Float((fundamental + overtone) * envelope)
        }

        let lowFuelDuration: Double = 0.62
        fxBuffers[.lowFuel] = makeBuffer(duration: lowFuelDuration) { t in
            let beepPhase: Double = t.truncatingRemainder(dividingBy: 0.31)
            let envelope: Double = beepPhase < 0.14 ? (1.0 - beepPhase / 0.14) : 0.0
            return Float(AudioEngine.square(2.0 * Double.pi * 1_120.0 * t) * envelope * 0.3)
        }

        let landDuration: Double = 0.35
        fxBuffers[.land] = makeBuffer(duration: landDuration) { t in
            let progress: Double = t / landDuration
            let frequency: Double = 120.0 - 60.0 * progress
            let envelope: Double = pow(1.0 - progress, 3.0)
            return Float(sin(2.0 * Double.pi * frequency * t) * envelope * 0.6)
        }

        let bossHitDuration: Double = 0.4
        fxBuffers[.bossHit] = makeBuffer(duration: bossHitDuration) { t in
            let progress: Double = t / bossHitDuration
            let frequency: Double = 180.0 - 120.0 * progress
            let body: Double = sin(2.0 * Double.pi * frequency * t) * 0.5
            let crack: Double = AudioEngine.noise(t, seed: 4.44) * 0.45
            let envelope: Double = pow(1.0 - progress, 2.4)
            return Float((body + crack) * envelope)
        }

        let gasBurstDuration: Double = 0.7
        fxBuffers[.gasBurst] = makeBuffer(duration: gasBurstDuration) { t in
            let progress: Double = t / gasBurstDuration
            let hiss: Double = AudioEngine.noise(t, seed: 6.66) * 0.55
            let attack: Double = min(1.0, progress * 12.0)
            let envelope: Double = attack * pow(1.0 - progress, 2.2)
            return Float(hiss * envelope)
        }

        let lavaHissDuration: Double = 0.9
        fxBuffers[.lavaHiss] = makeBuffer(duration: lavaHissDuration) { t in
            let progress: Double = t / lavaHissDuration
            let sizzle: Double = AudioEngine.noise(t, seed: 8.8) * 0.35
            let lowEnd: Double = sin(2.0 * Double.pi * 95.0 * t) * 0.2
            let envelope: Double = pow(1.0 - progress, 1.8)
            return Float((sizzle + lowEnd) * envelope)
        }

        let drillHitDuration: Double = 0.12
        fxBuffers[.drillHit] = makeBuffer(duration: drillHitDuration) { t in
            let progress: Double = t / drillHitDuration
            let click: Double = AudioEngine.noise(t, seed: 1.11) * 0.3
            let tone: Double = sin(2.0 * Double.pi * 260.0 * t) * 0.25
            let envelope: Double = pow(1.0 - progress, 3.0)
            return Float((click + tone) * envelope)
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


