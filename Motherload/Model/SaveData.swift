//
//  SaveData.swift
//  Motherload
//
//  Everything the miner owns, stored as JSON in the app's Documents folder.
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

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

    private enum CodingKeys: String, CodingKey {
        case version, money, tiers, consumables, cargo, maxDepth, recentRuns
        case seenTransmissions, defeatedBoss, totalEarned, runs
        case musicMuted, soundMuted, musicVolume, soundVolume, muted
        case worldSeed, minedTiles, minedBits
    }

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
        // New saves pack the cleared tiles into a base64 bitset; older saves
        // still carry the plain list of cleared tiles.
        if let packed = try c.decodeIfPresent(String.self, forKey: .minedBits) {
            minedTiles = SaveData.unpackMinedTiles(packed)
        } else {
            minedTiles = try c.decodeIfPresent([Int].self, forKey: .minedTiles) ?? []
        }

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

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(money, forKey: .money)
        try c.encode(tiers, forKey: .tiers)
        try c.encode(consumables, forKey: .consumables)
        try c.encode(cargo, forKey: .cargo)
        try c.encode(maxDepth, forKey: .maxDepth)
        try c.encode(recentRuns, forKey: .recentRuns)
        try c.encode(seenTransmissions, forKey: .seenTransmissions)
        try c.encode(defeatedBoss, forKey: .defeatedBoss)
        try c.encode(totalEarned, forKey: .totalEarned)
        try c.encode(runs, forKey: .runs)
        try c.encode(musicMuted, forKey: .musicMuted)
        try c.encode(soundMuted, forKey: .soundMuted)
        try c.encode(musicVolume, forKey: .musicVolume)
        try c.encode(soundVolume, forKey: .soundVolume)
        try c.encode(muted, forKey: .muted)
        try c.encode(worldSeed, forKey: .worldSeed)
        if !minedTiles.isEmpty {
            try c.encode(SaveData.packMinedTiles(minedTiles), forKey: .minedBits)
        }
    }

    /// The mine's cleared tiles as one bit per grid cell, base64 encoded: the
    /// whole 36 x 600 mine is 2.7 KB however many tunnels have been dug, so a
    /// save never grows with the mine.
    private static var minedTileCount: Int { World.cols * World.rows }

    private static func packMinedTiles(_ indices: [Int]) -> String {
        let count = minedTileCount
        var bytes = [UInt8](repeating: 0, count: (count + 7) / 8)
        for index in indices where index >= 0 && index < count {
            bytes[index >> 3] |= UInt8(1 << (index & 7))
        }
        return Data(bytes).base64EncodedString()
    }

    private static func unpackMinedTiles(_ packed: String) -> [Int] {
        guard let data = Data(base64Encoded: packed) else { return [] }
        let bytes = [UInt8](data)
        let count = min(bytes.count * 8, minedTileCount)
        var result: [Int] = []
        result.reserveCapacity(bytes.count * 2)
        for index in 0..<count {
            if bytes[index >> 3] & UInt8(1 << (index & 7)) != 0 {
                result.append(index)
            }
        }
        return result
    }
}

enum SaveStore {
    /// How many save files the player can keep side by side.
    static let slotCount = 3
    private static let slotKey = "motherloadSaveSlot"

    /// The save file currently in use, remembered between launches.
    static var currentSlot: Int {
        get {
            let stored = UserDefaults.standard.integer(forKey: slotKey)
            return (1...slotCount).contains(stored) ? stored : 1
        }
        set {
            UserDefaults.standard.set(min(max(1, newValue), slotCount), forKey: slotKey)
        }
    }

    /// Where slot 1's save lives. The app keeps it in Documents; the headless
    /// state checks point it at a temporary file instead.
    static var fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("motherload_save.json")
    }()

    /// The file for a save slot: slot 1 keeps the original save's name and the
    /// other slots sit beside it as their own files.
    static func url(for slot: Int) -> URL {
        guard slot > 1 else { return fileURL }
        let base = fileURL.deletingPathExtension().lastPathComponent
        return fileURL.deletingLastPathComponent()
            .appendingPathComponent("\(base)_slot\(slot).json")
    }

    /// Every disk operation runs one at a time on this background queue, so a
    /// save never sits on the frame path and later saves always land in order.
    private static let queue = DispatchQueue(label: "Motherload.SaveStore", qos: .utility)

    static func load() -> SaveData? {
        load(slot: currentSlot)
    }

    static func load(slot: Int) -> SaveData? {
        // Let any queued save finish first so a reload sees what was written.
        queue.sync {}
        guard let data = try? Data(contentsOf: url(for: slot)) else { return nil }
        return try? JSONDecoder().decode(SaveData.self, from: data)
    }

    /// True when a slot has a save file on disk.
    static func hasSave(slot: Int) -> Bool {
        queue.sync {}
        return FileManager.default.fileExists(atPath: url(for: slot).path)
    }

    static func save(_ data: SaveData) {
        save(data, slot: currentSlot)
    }

    static func save(_ data: SaveData, slot: Int) {
        let url = url(for: slot)
        let token = beginBackgroundTask()
        queue.async {
            defer { endBackgroundTask(token) }
            do {
                let encoded = try JSONEncoder().encode(data)
                try encoded.write(to: url, options: .atomic)
            } catch {
                #if DEBUG
                print("Motherload: save failed — \(error)")
                #endif
            }
        }
    }

    /// Waits for the queued saves to reach the file, for callers that need to
    /// read the save straight back.
    static func flush() {
        queue.sync {}
    }

    static func clear() {
        clear(slot: currentSlot)
    }

    static func clear(slot: Int) {
        let url = url(for: slot)
        queue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    #if canImport(UIKit)
    private typealias BackgroundToken = UIBackgroundTaskIdentifier

    /// Keeps the app awake long enough for a queued save to finish when the
    /// write starts as the app goes to the background.
    private static func beginBackgroundTask() -> BackgroundToken {
        guard Thread.isMainThread else { return .invalid }
        return UIApplication.shared.beginBackgroundTask(withName: "Motherload save") {}
    }

    private static func endBackgroundTask(_ token: BackgroundToken) {
        guard token != .invalid else { return }
        DispatchQueue.main.async { UIApplication.shared.endBackgroundTask(token) }
    }
    #else
    private typealias BackgroundToken = Int
    private static func beginBackgroundTask() -> BackgroundToken { 0 }
    private static func endBackgroundTask(_ token: BackgroundToken) {}
    #endif
}
