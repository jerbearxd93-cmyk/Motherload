//
//  Stubs.swift
//  Headless state checks
//
//  Stand-ins for the audio and haptic engines so the real GameViewModel can
//  run on a Mac command line with no AVAudioEngine, UIKit or simulator.
//

import Foundation
import Combine

enum RunHaptic {
    case clink
    case blast
    case breach
}

enum Haptics {
    static func tap(_ kind: RunHaptic) {}
}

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

final class AudioEngine {
    static let shared = AudioEngine()

    var isMusicMuted = false
    var isSoundMuted = false
    var musicVolume = 1.0
    var soundVolume = 1.0
    private(set) var drillTier = 0
    private(set) var played: [Sound] = []

    func setDrillTier(_ tier: Int) {
        drillTier = tier
    }

    func play(_ sound: Sound, volume: Double? = nil) {
        played.append(sound)
    }

    func resetLog() {
        played.removeAll()
    }
}
