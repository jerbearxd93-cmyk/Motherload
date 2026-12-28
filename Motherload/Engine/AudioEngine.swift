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
    case gasSeep
    case lavaHiss
    case lavaBubble
    case radiatorHiss
    case surfaceChime
    case radioPing
    case radioStatic
    case caveDrip
    case guardianAlert
    case boulderThud
    case nightWind
    case hullCreak
    case thunder
    case cricketChirp
    case saveChime
    case quakeRumble
    case drillHit
    case type
}

enum LoopSound: Hashable, CaseIterable {
    case drill
    case thruster
}

/// The game's music: one loop for the title screen, the mine, the shops and
/// the boss.
enum SoundTrack: String {
    case home = "music_home"
    case level = "music_level"
    case shop = "music_shop"
    case boss = "music_boss"
}

final class AudioEngine: ObservableObject {

    static let shared = AudioEngine()

    /// True while the player has the music silenced: the mine, shop and boss
    /// music play at zero volume.
    @Published var isMusicMuted: Bool = false {
        didSet { applyMusicMute() }
    }

    /// True while the player has the sounds silenced: the drill, clinks,
    /// blasts, transmissions and shop sounds all stay quiet.
    @Published var isSoundMuted: Bool = false {
        didSet { applySoundMute() }
    }

    /// How loud the music plays, from silent to full: the options card's
    /// slider sets it, while the switch mutes the music without losing it.
    @Published var musicVolume: Double = 1.0 {
        didSet { applyMusicMute() }
    }

    /// How loud the sounds play, from silent to full: the options card's
    /// slider sets it, while the switch mutes them without losing it.
    @Published var soundVolume: Double = 1.0 {
        didSet { applySoundMute() }
    }

    private let engine = AVAudioEngine()
    private let sampleRate: Double = 44_100
    private var loopPlayers: [LoopSound: AVAudioPlayerNode] = [:]
    private var loopBuffers: [LoopSound: AVAudioPCMBuffer] = [:]
    /// Vary only the drill's playback speed, raising its pitch along with it.
    private let drillSpeed = AVAudioUnitVarispeed()
    private var activeLoops: Set<LoopSound> = []
    /// The low rumble that rolls under the boss music as the guardian wakes:
    /// its own looping player, rendered buffer and how loudly it plays.
    private let wakePlayer = AVAudioPlayerNode()
    private var wakeBuffer: AVAudioPCMBuffer?
    private var wakeLevel: Float = 0
    private var fxPlayers: [AVAudioPlayerNode] = []
    private var fxBuffers: [Sound: AVAudioPCMBuffer] = [:]
    private var fxCursor = 0
    private var format: AVAudioFormat
    private var isRunning = false

    // The original game's sound files, played when they are bundled.
    private var musicPlayer: AVAudioPlayer?
    private var currentTrack: SoundTrack?
    private var musicDucked = false
    private var loopFilePlayers: [LoopSound: AVAudioPlayer] = [:]
    private var fxFilePlayers: [String: [AVAudioPlayer]] = [:]
    private var fxFileCursor: [String: Int] = [:]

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
            if loop == .drill {
                let drillFormat = loopBuffers[.drill]?.format ?? format
                engine.attach(drillSpeed)
                engine.connect(player, to: drillSpeed, format: drillFormat)
                engine.connect(drillSpeed, to: engine.mainMixerNode, format: drillFormat)
            } else {
                engine.connect(player, to: engine.mainMixerNode, format: format)
            }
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
        engine.attach(wakePlayer)
        engine.connect(wakePlayer, to: engine.mainMixerNode, format: format)
        wakePlayer.volume = 0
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
            if let buffer = wakeBuffer {
                wakePlayer.scheduleBuffer(buffer, at: nil, options: .loops,
                                           completionHandler: nil)
                wakePlayer.play()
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

    /// Change speed in place without interrupting or rescheduling the loop.
    func setDrillTier(_ tier: Int) {
        let fitted = min(max(0, tier), UpgradeCategory.drill.maxTier)
        drillSpeed.rate = 1 + 0.05 * Float(fitted)
    }

    private func applyMusicMute() {
        musicPlayer?.volume = isMusicMuted ? 0 : musicLevel
    }

    /// The sound slider's setting, between silent and full.
    private var soundGain: Float {
        Float(min(1, max(0, soundVolume)))
    }

    /// The music slider's setting, between silent and full.
    private var musicGain: Float {
        Float(min(1, max(0, musicVolume)))
    }

    private func applySoundMute() {
        wakePlayer.volume = isSoundMuted ? 0 : wakeLevel * soundGain
        if isSoundMuted {
            for player in loopPlayers.values { player.volume = 0 }
            for player in loopFilePlayers.values { player.volume = 0 }
            engine.mainMixerNode.outputVolume = 0
        } else {
            engine.mainMixerNode.outputVolume = 1
            for (loop, player) in loopPlayers {
                player.volume = activeLoops.contains(loop) ? loopVolume(loop) * soundGain : 0
            }
            for (loop, player) in loopFilePlayers {
                player.volume = activeLoops.contains(loop) ? loopVolume(loop) * soundGain : 0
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
        guard !isSoundMuted, soundGain > 0.001 else { return }
        let gain = volume * soundGain
        // The original's sound file plays first; synthesised sound stands in.
        if let name = AudioEngine.soundFile(sound), playFile(name, volume: gain) { return }
        startEngine()
        guard isRunning, let buffer = fxBuffers[sound], !fxPlayers.isEmpty else { return }
        let player = fxPlayers[fxCursor % fxPlayers.count]
        fxCursor &+= 1
        player.volume = gain
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    /// Plays the original game's music on a loop; nil stops it.
    func setMusic(_ track: SoundTrack?) {
        guard track != currentTrack else { return }
        currentTrack = track
        musicPlayer?.stop()
        musicPlayer = nil
        guard let track, let url = AudioEngine.fileURL(track.rawValue),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = isMusicMuted ? 0 : musicLevel
        player.prepareToPlay()
        player.play()
        musicPlayer = player
    }

    /// Lowers the music to about a third of its volume while the radio
    /// intercom or a shop panel covers the mine, and brings it back up after.
    func duckMusic(_ ducked: Bool) {
        guard ducked != musicDucked else { return }
        musicDucked = ducked
        musicPlayer?.setVolume(isMusicMuted ? 0 : musicLevel, fadeDuration: 0.15)
    }

    /// How loud the music plays: its usual level at the slider's setting,
    /// and a third of that while ducked.
    private var musicLevel: Float {
        let level = AudioEngine.baseMusicVolume * musicGain
        return musicDucked ? level / 3 : level
    }

    func startLoop(_ loop: LoopSound, volume: Float? = nil) {
        activeLoops.insert(loop)
        if let player = loopFilePlayer(loop) {
            player.volume = isSoundMuted ? 0 : (volume ?? loopVolume(loop)) * soundGain
            if !player.isPlaying { player.play() }
            return
        }
        startEngine()
        guard let player = loopPlayers[loop] else { return }
        if !player.isPlaying { player.play() }
        player.volume = isSoundMuted ? 0 : (volume ?? loopVolume(loop)) * soundGain
    }

    func stopLoop(_ loop: LoopSound) {
        activeLoops.remove(loop)
        loopPlayers[loop]?.volume = 0
        loopFilePlayers[loop]?.pause()
    }

    func setLoopActive(_ loop: LoopSound, _ active: Bool) {
        if active { startLoop(loop) } else { stopLoop(loop) }
    }

    func stopAllLoops() {
        for loop in LoopSound.allCases { stopLoop(loop) }
    }

    /// Sets how loudly the guardian's wake rumble rolls: 0 silences it and 1
    /// is full, scaled by the sounds' mute switch and their slider. The
    /// scene drives it through the intro and back to 0 when the fight begins
    /// or an overlay covers the hall.
    func setBossWake(_ level: Float) {
        let wanted = max(0, min(1, level))
        if wanted > 0.001 { startEngine() }
        wakeLevel = wanted
        wakePlayer.volume = isSoundMuted ? 0 : wakeLevel * soundGain * 0.6
    }

    func handleBackgrounding() {
        stopAllLoops()
        musicPlayer?.pause()
        if engine.isRunning { engine.pause() }
        isRunning = false
    }

    func handleForegrounding() {
        musicPlayer?.play()
        startEngine()
    }

    // MARK: - Bundled sound files

    private static let baseMusicVolume: Float = 0.45

    /// Where the original game's file for a sound lives, when it is bundled.
    private static func fileURL(_ name: String) -> URL? {
        for folder in ["Audio", nil] as [String?] {
            for ext in ["mp3", "m4a", "wav"] {
                if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: folder) {
                    return url
                }
            }
        }
        return nil
    }

    /// The original game's file name for a one-shot sound.
    private static func soundFile(_ sound: Sound) -> String? {
        switch sound {
        case .oreCollect: return "sfx_mineralget"
        case .explosion: return "sfx_dynamite"
        case .refuel: return "sfx_refuel"
        case .repair: return "sfx_nanobots"
        case .purchase: return "sfx_purchase"
        case .sale: return "sfx_sellminerals"
        case .upgrade: return "sfx_selectupgrade"
        case .transmission: return "sfx_transmission"
        case .victory: return nil
        case .lowFuel: return "sfx_fuellow"
        case .land: return "sfx_crash"
        case .bossHit: return "sfx_bosshit"
        case .gasBurst: return nil
        case .gasSeep: return nil
        case .lavaHiss: return "sfx_lava"
        case .lavaBubble: return nil
        case .radiatorHiss: return nil
        case .surfaceChime: return nil
        case .radioPing: return nil
        case .radioStatic: return nil
        case .caveDrip: return nil
        case .guardianAlert: return nil
        case .boulderThud: return nil
        case .nightWind: return nil
        case .hullCreak: return nil
        case .thunder: return nil
        case .cricketChirp: return nil
        case .saveChime: return nil
        case .quakeRumble: return nil
        case .drillHit: return "sfx_clink"
        case .type: return "sfx_type"
        }
    }

    /// Play the bundled drill through the same varispeed node as its fallback.
    private func bundledDrill() -> AVAudioPCMBuffer? {
        guard let url = AudioEngine.fileURL("loop_drill"),
              let file = try? AVAudioFile(forReading: url), file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil, buffer.frameLength > 0 else { return nil }
        return buffer
    }

    private func playFile(_ name: String, volume: Float) -> Bool {
        guard let url = AudioEngine.fileURL(name) else { return false }
        do {
            var pool = fxFilePlayers[name] ?? []
            if pool.count < 3 {
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                pool.append(player)
                fxFilePlayers[name] = pool
            }
            guard !pool.isEmpty else { return false }
            let index = (fxFileCursor[name] ?? 0) % pool.count
            fxFileCursor[name] = index + 1
            let player = pool[index]
            player.stop()
            player.currentTime = 0
            player.volume = volume
            player.play()
            return true
        } catch {
            return false
        }
    }

    private func loopFilePlayer(_ loop: LoopSound) -> AVAudioPlayer? {
        if let player = loopFilePlayers[loop] { return player }
        guard loop == .thruster, let url = AudioEngine.fileURL("loop_rotor"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.numberOfLoops = -1
        player.prepareToPlay()
        loopFilePlayers[loop] = player
        return player
    }

    // MARK: - Buffer synthesis

    private func buildBuffers() {
        let drillDuration: Double = 0.5
        loopBuffers[.drill] = bundledDrill() ?? makeBuffer(duration: drillDuration) { t in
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

        // A gas pocket seeping beside the pod: a soft breathy hiss that wells
        // up and slips away, so a pocket reads by ear before the drill hits it.
        let gasSeepDuration: Double = 0.55
        fxBuffers[.gasSeep] = makeBuffer(duration: gasSeepDuration) { t in
            let progress: Double = t / gasSeepDuration
            let swell: Double = sin(.pi * pow(progress, 0.8))
            let air: Double = AudioEngine.noise(t * 1.6, seed: 6.18) * 0.4
            let leak: Double = AudioEngine.noise(t * 0.45, seed: 3.42) * 0.22
            let whistle: Double = sin(2.0 * Double.pi * (1_640.0 + 260.0 * progress) * t) * 0.06
            return Float((air + leak + whistle) * swell * 0.7)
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

        // The guardian breaks out into its true form: a short, soft two-tone
        // alert that drops down a step and fades, so the change reads.
        let guardianAlertDuration: Double = 0.5
        fxBuffers[.guardianAlert] = makeBuffer(duration: guardianAlertDuration) { t in
            let attack: Double = min(1.0, t * 90.0)
            let firstWindow: Double = max(0, 1 - t / 0.22)
            let secondWindow: Double = t >= 0.2 ? max(0, 1 - (t - 0.2) / 0.3) : 0
            let first: Double = (sin(2.0 * Double.pi * 659.25 * t)
                + sin(2.0 * Double.pi * 1_318.5 * t) * 0.25) * firstWindow
            let second: Double = (sin(2.0 * Double.pi * 493.88 * t)
                + sin(2.0 * Double.pi * 987.76 * t) * 0.25) * secondWindow
            return Float((first + second * 0.9) * attack * 0.3)
        }

        // A cave drip deep in the mine: a soft low plop with a tiny splash
        // that falls away, so the deep rock reads as old and wet.
        let caveDripDuration: Double = 0.16
        fxBuffers[.caveDrip] = makeBuffer(duration: caveDripDuration) { t in
            let progress: Double = t / caveDripDuration
            let frequency: Double = 420.0 - 220.0 * progress
            let plop: Double = sin(2.0 * Double.pi * frequency * t) * 0.55
            let splash: Double = AudioEngine.noise(t, seed: 2.87) * 0.1
            let envelope: Double = pow(1.0 - progress, 2.6)
            return Float((plop + splash) * envelope * 0.9)
        }

        // The radio call opening: a short soft two-note ping that reads as a
        // transmission coming in before its letters type out.
        let radioPingDuration: Double = 0.34
        fxBuffers[.radioPing] = makeBuffer(duration: radioPingDuration) { t in
            let attack: Double = min(1.0, t * 120.0)
            let firstWindow: Double = max(0, 1 - t / 0.16)
            let secondWindow: Double = t >= 0.14 ? max(0, 1 - (t - 0.14) / 0.2) : 0
            let first: Double = sin(2.0 * Double.pi * 880.0 * t) * firstWindow
            let second: Double = sin(2.0 * Double.pi * 1_174.66 * t) * secondWindow
            return Float((first + second * 0.9) * attack * 0.3)
        }

        // Static bursting out of the radio as a garbled call comes in near the
        // core: a rough hiss of crackling noise that breaks up and stutters as
        // it fades, before the usual ping.
        let radioStaticDuration: Double = 0.4
        fxBuffers[.radioStatic] = makeBuffer(duration: radioStaticDuration) { t in
            let progress: Double = t / radioStaticDuration
            let crackle: Double = 0.55 + 0.45 * sin(2.0 * Double.pi * 31.0 * t + 0.6)
            let hiss: Double = AudioEngine.noise(t * 2.3, seed: 4.92) * 0.5
            let buzz: Double = AudioEngine.noise(t * 0.7, seed: 9.37) * 0.35
            let stutter: Double = sin(2.0 * Double.pi * 7.0 * t) > -0.35 ? 1.0 : 0.25
            let attack: Double = min(1.0, progress * 30.0)
            let envelope: Double = attack * pow(1.0 - progress, 1.2)
            return Float((hiss + buzz) * crackle * stutter * envelope * 0.8)
        }

        // The pod breaks the surface after a dive: a soft low two-note chime
        // that rings once and fades away.
        let surfaceChimeDuration: Double = 0.6
        fxBuffers[.surfaceChime] = makeBuffer(duration: surfaceChimeDuration) { t in
            let attack: Double = min(1.0, t * 80.0)
            let firstWindow: Double = max(0, 1 - t / 0.28)
            let secondWindow: Double = t >= 0.22 ? max(0, 1 - (t - 0.22) / 0.38) : 0
            let first: Double = sin(2.0 * Double.pi * 523.25 * t) * firstWindow
            let second: Double = sin(2.0 * Double.pi * 783.99 * t) * secondWindow
            return Float((first + second * 0.85) * attack * 0.35)
        }

        // The radiator cooling the pod after lava burns it: a short, soft
        // steam hiss that fades quickly away.
        let radiatorHissDuration: Double = 0.42
        fxBuffers[.radiatorHiss] = makeBuffer(duration: radiatorHissDuration) { t in
            let progress: Double = t / radiatorHissDuration
            let hiss: Double = AudioEngine.noise(t, seed: 7.73) * 0.42
            let steam: Double = sin(2.0 * Double.pi * 5_400.0 * t)
                * sin(2.0 * Double.pi * 1_900.0 * t) * 0.1
            let attack: Double = min(1.0, progress * 20.0)
            let envelope: Double = attack * pow(1.0 - progress, 2.2)
            return Float((hiss + steam) * envelope * 0.8)
        }

        // The drill meets a solid boulder it cannot cut: a soft low metallic
        // thud that drops and fades, so the boulder reads as blocking it.
        let boulderThudDuration: Double = 0.22
        fxBuffers[.boulderThud] = makeBuffer(duration: boulderThudDuration) { t in
            let progress: Double = t / boulderThudDuration
            let frequency: Double = 160.0 - 80.0 * progress
            let thump: Double = sin(2.0 * Double.pi * frequency * t) * 0.55
            let ring: Double = (sin(2.0 * Double.pi * 520.0 * t) * 0.16
                + sin(2.0 * Double.pi * 830.0 * t) * 0.08) * pow(1.0 - progress, 5.0)
            let clank: Double = AudioEngine.noise(t, seed: 3.33) * 0.18
            let attack: Double = min(1.0, progress * 24.0)
            let envelope: Double = attack * pow(1.0 - progress, 2.6)
            return Float((thump + ring + clank) * envelope)
        }

        // The night air over the surface: a soft low wind gust that sighs in
        // and trails away, so the town reads as night like the stars do.
        let nightWindDuration: Double = 1.8
        fxBuffers[.nightWind] = makeBuffer(duration: nightWindDuration) { t in
            let progress: Double = t / nightWindDuration
            let swell: Double = sin(.pi * pow(progress, 0.7))
            let flutter: Double = 0.62 + 0.38 * sin(2.0 * Double.pi * 1.1 * t + 0.5)
            let air: Double = AudioEngine.noise(t * 0.3, seed: 6.42) * 0.42
                + AudioEngine.noise(t * 1.7, seed: 3.71) * 0.14
            let body: Double = sin(2.0 * Double.pi * (130.0 + 50.0 * progress) * t) * 0.16
            let trail: Double = pow(1.0 - progress, 1.2)
            return Float((air * flutter + body) * swell * trail * 0.7)
        }

        // The hull straining under its low-hull warning: a short soft low
        // metallic creak that bends down and fades, so a damaged hull reads
        // by ear as well as on the HUD and the flickering lamp.
        let hullCreakDuration: Double = 0.36
        fxBuffers[.hullCreak] = makeBuffer(duration: hullCreakDuration) { t in
            let progress: Double = t / hullCreakDuration
            let frequency: Double = 130.0 - 45.0 * progress
            let stick: Double = 0.55 + 0.45 * sin(2.0 * Double.pi * 26.0 * t)
            let groan: Double = sin(2.0 * Double.pi * frequency * t) * 0.45 * stick
            let ring: Double = sin(2.0 * Double.pi * 340.0 * t) * 0.1 * pow(1.0 - progress, 4.0)
            let scrape: Double = AudioEngine.noise(t, seed: 2.41) * 0.14 * stick
            let attack: Double = min(1.0, progress * 18.0)
            let envelope: Double = attack * pow(1.0 - progress, 1.8)
            return Float((groan + ring + scrape) * envelope)
        }

        // Thunder rolling after a flash of lightning: a soft low roll of
        // rumbling growl that swells and dies away, so the storm reads by ear.
        let thunderDuration: Double = 2.4
        fxBuffers[.thunder] = makeBuffer(duration: thunderDuration) { t in
            let progress: Double = t / thunderDuration
            let roll: Double = 0.55 + 0.45 * sin(2.0 * Double.pi * 1.7 * t + 0.3)
            let rumble: Double = sin(2.0 * Double.pi * (58.0 - 14.0 * progress) * t) * 0.4 * roll
            let growl: Double = sin(2.0 * Double.pi * 92.0 * t)
                * sin(2.0 * Double.pi * 41.0 * t) * 0.2
            let wash: Double = AudioEngine.noise(t * 0.25, seed: 7.37) * 0.35 * roll
            let attack: Double = min(1.0, progress * 14.0)
            let envelope: Double = attack * pow(1.0 - progress, 1.6)
            return Float((rumble + growl + wash) * envelope)
        }

        // Crickets over the night town: a soft dry two-pulse trill that reads
        // quietly at night like the stars and the night wind.
        let cricketDuration: Double = 0.26
        fxBuffers[.cricketChirp] = makeBuffer(duration: cricketDuration) { t in
            let firstWindow: Double = t < 0.09 ? sin(.pi * t / 0.09) : 0
            let secondWindow: Double = t >= 0.14 && t < 0.23 ? sin(.pi * (t - 0.14) / 0.09) : 0
            let window: Double = firstWindow + secondWindow
            let carrier: Double = sin(2.0 * Double.pi * 1_950.0 * t) * 0.55
                + sin(2.0 * Double.pi * 2_920.0 * t) * 0.22
            let grit: Double = AudioEngine.noise(t, seed: 4.81) * 0.08
            return Float((carrier + grit) * window * 0.55)
        }

        // The save probe writing the run: a soft two-note confirmation chime
        // that rings once after the lens flashes and fades away.
        let saveChimeDuration: Double = 0.5
        fxBuffers[.saveChime] = makeBuffer(duration: saveChimeDuration) { t in
            let attack: Double = min(1.0, t * 90.0)
            let firstWindow: Double = max(0, 1 - t / 0.2)
            let secondWindow: Double = t >= 0.16 ? max(0, 1 - (t - 0.16) / 0.34) : 0
            let first: Double = sin(2.0 * Double.pi * 659.25 * t) * firstWindow
            let second: Double = sin(2.0 * Double.pi * 987.77 * t) * secondWindow
            return Float((first + second * 0.9) * attack * 0.32)
        }

        // A tremor rolling through the deep mine: a low heavy rumble of two
        // deep tones grinding together under a rough wash of rock, swelling
        // in quickly and trailing away as the quake settles.
        let quakeRumbleDuration: Double = 2.0
        fxBuffers[.quakeRumble] = makeBuffer(duration: quakeRumbleDuration) { t in
            let progress: Double = t / quakeRumbleDuration
            let shake: Double = 0.6 + 0.4 * sin(2.0 * Double.pi * 6.5 * t + 0.4)
            let deep: Double = sin(2.0 * Double.pi * (42.0 - 8.0 * progress) * t) * 0.55
                + sin(2.0 * Double.pi * 63.0 * t) * 0.25
            let grind: Double = sin(2.0 * Double.pi * 118.0 * t)
                * sin(2.0 * Double.pi * 37.0 * t) * 0.18
            let rock: Double = AudioEngine.noise(t * 0.35, seed: 5.17) * 0.3 * shake
            let attack: Double = min(1.0, progress * 10.0)
            let envelope: Double = attack * pow(1.0 - progress, 1.3)
            return Float((deep + grind + rock) * shake * envelope * 0.9)
        }

        // A lava pocket's bubbling tick: a soft low plop that slides up and
        // bursts, so a hot pocket reads before the pod breaks into it.
        let lavaBubbleDuration: Double = 0.14
        fxBuffers[.lavaBubble] = makeBuffer(duration: lavaBubbleDuration) { t in
            let progress: Double = t / lavaBubbleDuration
            let frequency: Double = 150.0 + 130.0 * progress
            let bubble: Double = sin(2.0 * Double.pi * frequency * t) * 0.5
            let pop: Double = AudioEngine.noise(t, seed: 5.31) * 0.12
            let envelope: Double = sin(.pi * progress) * pow(1.0 - progress, 1.4)
            return Float((bubble + pop) * envelope)
        }

        // The transmission's key clicks, one every third character: a quick
        // high blip that stands in until the original's file plays.
        let typeDuration: Double = 0.035
        fxBuffers[.type] = makeBuffer(duration: typeDuration) { t in
            let progress: Double = t / typeDuration
            let click: Double = AudioEngine.noise(t, seed: 9.13) * 0.55
            let tone: Double = sin(2.0 * Double.pi * 1_900.0 * t) * 0.35
            let envelope: Double = pow(1.0 - progress, 2.0)
            return Float((click + tone) * envelope * 0.6)
        }

        // The guardian's wake: a low, slow rumble of two deep tones beating
        // under a rough growl, rolling without a seam as it loops.
        let wakeDuration: Double = 1.2
        wakeBuffer = makeBuffer(duration: wakeDuration) { t in
            let roll: Double = 0.62 + 0.38 * sin(2.0 * Double.pi * 2.0 * t / wakeDuration + 0.7)
            let deep: Double = sin(2.0 * Double.pi * 40.0 * t) * 0.55
                + sin(2.0 * Double.pi * 55.0 * t) * 0.3
            let rough: Double = sin(2.0 * Double.pi * 120.0 * t)
                * sin(2.0 * Double.pi * 80.0 * t) * 0.22
            return Float((deep + rough) * roll * 0.85)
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


