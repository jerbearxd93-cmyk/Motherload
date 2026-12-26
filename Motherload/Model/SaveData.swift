//
//  SaveData.swift
//  Motherload
//
//  Everything the miner owns, stored as JSON in the app's Documents folder.
//

import Foundation

/// One run in the title screen's log of the last runs: the deepest depth it
/// reached and what it earned.
struct RunRecord: Codable, Equatable {
    var depth: Double
    var earned: Int
}

struct SaveData: Codable {
    /// Version 2 is the original 36 x 600 mine; older saves start a fresh mine.
    var version: Int = 2
    var money: Int = 0
    var tiers: [String: Int] = [:]
    var consumables: [String: Int] = [:]
    var cargo: [String: Int] = [:]
    var maxDepth: Double = 0
    /// The last three runs, newest first, shown on the title screen.
    var recentRuns: [RunRecord] = []
    var seenTransmissions: [Int] = []
    var defeatedBoss: Bool = false
    var totalEarned: Int = 0
    var runs: Int = 1
    /// The music and the sounds are muted apart: the music follows
    /// `musicMuted`, everything else `soundMuted`.
    var musicMuted: Bool = false
    var soundMuted: Bool = false
    /// How loud each plays, from silent to full: saves from before the
    /// sliders load at full volume.
    var musicVolume: Double = 1.0
    var soundVolume: Double = 1.0
    /// The single mute flag older saves carry: it turns both off.
    var muted: Bool = false
    var worldSeed: UInt64 = 0
    var minedTiles: [Int] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        money = try c.decodeIfPresent(Int.self, forKey: .money) ?? 0
        tiers = try c.decodeIfPresent([String: Int].self, forKey: .tiers) ?? [:]
        consumables = try c.decodeIfPresent([String: Int].self, forKey: .consumables) ?? [:]
        cargo = try c.decodeIfPresent([String: Int].self, forKey: .cargo) ?? [:]
        maxDepth = try c.decodeIfPresent(Double.self, forKey: .maxDepth) ?? 0
        recentRuns = try c.decodeIfPresent([RunRecord].self, forKey: .recentRuns) ?? []
        seenTransmissions = try c.decodeIfPresent([Int].self, forKey: .seenTransmissions) ?? []
        defeatedBoss = try c.decodeIfPresent(Bool.self, forKey: .defeatedBoss) ?? false
        totalEarned = try c.decodeIfPresent(Int.self, forKey: .totalEarned) ?? 0
        runs = try c.decodeIfPresent(Int.self, forKey: .runs) ?? 1
        muted = try c.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        musicMuted = try c.decodeIfPresent(Bool.self, forKey: .musicMuted) ?? muted
        soundMuted = try c.decodeIfPresent(Bool.self, forKey: .soundMuted) ?? muted
        musicVolume = try c.decodeIfPresent(Double.self, forKey: .musicVolume) ?? 1
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 1
        worldSeed = try c.decodeIfPresent(UInt64.self, forKey: .worldSeed) ?? 0
        minedTiles = try c.decodeIfPresent([Int].self, forKey: .minedTiles) ?? []

        if version < 2 {
            // The mine grew to the original's 36 x 600 rows to 10,000 feet and
            // the transmissions were rewritten, so the old tunnels start over.
            version = 2
            worldSeed = 0
            minedTiles = []
            seenTransmissions = []
            maxDepth = 0
            recentRuns = []
            defeatedBoss = false
        }
    }
}

enum SaveStore {
    /// Where the save lives. The app keeps it in Documents; the headless state
    /// checks point it at a temporary file instead.
    static var fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("motherload_save.json")
    }()

    static func load() -> SaveData? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(SaveData.self, from: data)
    }

    static func save(_ data: SaveData) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let encoded = try encoder.encode(data)
            try encoded.write(to: fileURL, options: .atomic)
        } catch {
            #if DEBUG
            print("Motherload: save failed — \(error)")
            #endif
        }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
