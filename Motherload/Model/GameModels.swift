//
//  GameModels.swift
//  Motherload
//
//  Authentic data tables: ores, artifacts, upgrades, consumables, buildings
//  and the transmissions leading to the final confrontation.
//

import Foundation
import UIKit

// MARK: - World geometry

enum World {
    /// Size of one grid cell in points.
    static let tile: CGFloat = 30
    /// How many cells wide the mine is.
    static let cols: Int = 40
    /// Feet of depth represented by one cell.
    static let feetPerTile: CGFloat = 20
    /// Deepest point of the mine.
    static let maxFeet: Double = 7000
    /// Row above which everything is bedrock (the floor of the world).
    static let bedrockRow: Int = 350
    /// Total rows, including the bedrock floor.
    static let rows: Int = 354

    static var widthPoints: CGFloat { CGFloat(cols) * tile }
    static var heightPoints: CGFloat { CGFloat(rows) * tile }

    /// Top edge (in scene coordinates) of a row. Row 0 starts just below the surface.
    static func yTop(forRow row: Int) -> CGFloat { -CGFloat(row) * tile }

    static func row(forY y: CGFloat) -> Int { Int(floor(-y / tile)) }
    static func col(forX x: CGFloat) -> Int { Int(floor(x / tile)) }

    static func feet(forY y: CGFloat) -> Double {
        max(0, Double(-y / tile) * Double(feetPerTile))
    }

    static func feet(forRow row: Int) -> Double {
        (Double(row) + 0.5) * Double(feetPerTile)
    }
}

// MARK: - Tiles

enum TileKind: Int, Codable {
    case empty = 0
    case dirt = 1
    case hardRock = 2
    case boulder = 3
    case gas = 4
    case lava = 5
    case bedrock = 6

    var isSolid: Bool { self != .empty }

    var drillable: Bool {
        switch self {
        case .dirt, .hardRock, .gas, .lava: return true
        case .empty, .boulder, .bedrock: return false
        }
    }

    var hardness: CGFloat {
        switch self {
        case .dirt: return 1.0
        case .hardRock: return 2.6
        case .gas: return 0.55
        case .lava: return 1.7
        case .boulder, .bedrock, .empty: return 999
        }
    }
}

struct Tile: Equatable {
    var kind: TileKind
    var ore: OreKind?

    init(kind: TileKind, ore: OreKind? = nil) {
        self.kind = kind
        self.ore = ore
    }

    init(code: Int) {
        self.kind = TileKind(rawValue: code / 100) ?? .empty
        let oreCode = code % 100
        if oreCode > 0 && oreCode <= OreKind.allCases.count {
            self.ore = OreKind.allCases[oreCode - 1]
        } else {
            self.ore = nil
        }
    }

    var code: Int { kind.rawValue * 100 + (ore?.code ?? 0) }
}

// MARK: - Ores and artifacts

enum OreKind: String, Codable, CaseIterable, Identifiable {
    case ironium
    case bronzium
    case silverium
    case goldium
    case platinum
    case einsteinium
    case emerald
    case ruby
    case diamond
    case amazonite
    case dinosaurBones
    case religiousArtifact
    case martianSkeleton

    var id: String { rawValue }

    var code: Int { (OreKind.allCases.firstIndex(of: self) ?? 0) + 1 }

    var displayName: String {
        switch self {
        case .ironium: return "Ironium"
        case .bronzium: return "Bronzium"
        case .silverium: return "Silverium"
        case .goldium: return "Goldium"
        case .platinum: return "Platinum"
        case .einsteinium: return "Einsteinium"
        case .emerald: return "Emerald"
        case .ruby: return "Ruby"
        case .diamond: return "Diamond"
        case .amazonite: return "Amazonite"
        case .dinosaurBones: return "Dinosaur Bones"
        case .religiousArtifact: return "Religious Artifact"
        case .martianSkeleton: return "Martian Skeleton"
        }
    }

    /// Cash paid by the Mineral Processor for one unit.
    var value: Int {
        switch self {
        case .ironium: return 30
        case .bronzium: return 60
        case .silverium: return 100
        case .goldium: return 250
        case .platinum: return 750
        case .einsteinium: return 2_000
        case .emerald: return 5_000
        case .ruby: return 10_000
        case .diamond: return 20_000
        case .amazonite: return 50_000
        case .dinosaurBones: return 1_000
        case .religiousArtifact: return 2_500
        case .martianSkeleton: return 5_000
        }
    }

    /// Cargo weight of one unit.
    var weight: Int {
        switch self {
        case .ironium, .bronzium, .silverium, .goldium: return 30
        case .platinum, .einsteinium, .emerald, .ruby, .diamond, .amazonite: return 20
        case .dinosaurBones, .religiousArtifact, .martianSkeleton: return 40
        }
    }

    /// Depth band in which the ore can be found.
    var depthBand: ClosedRange<Double> {
        switch self {
        case .ironium: return 40...1_400
        case .bronzium: return 220...2_400
        case .silverium: return 520...3_400
        case .goldium: return 900...4_400
        case .platinum: return 1_400...5_400
        case .einsteinium: return 2_400...6_400
        case .emerald: return 3_000...7_000
        case .ruby: return 3_800...7_000
        case .diamond: return 4_500...7_000
        case .amazonite: return 5_400...7_000
        case .dinosaurBones: return 800...7_000
        case .religiousArtifact: return 1_800...7_000
        case .martianSkeleton: return 3_200...7_000
        }
    }

    /// Relative rarity inside the band (higher is more common).
    var spawnWeight: Double {
        switch self {
        case .ironium: return 100
        case .bronzium: return 72
        case .silverium: return 52
        case .goldium: return 34
        case .platinum: return 20
        case .einsteinium: return 11
        case .emerald: return 6
        case .ruby: return 3.4
        case .diamond: return 1.8
        case .amazonite: return 0.8
        case .dinosaurBones: return 2.2
        case .religiousArtifact: return 1.4
        case .martianSkeleton: return 0.9
        }
    }

    var isArtifact: Bool {
        switch self {
        case .dinosaurBones, .religiousArtifact, .martianSkeleton: return true
        default: return false
        }
    }

    var color: UIColor {
        switch self {
        case .ironium: return UIColor(red: 0.62, green: 0.55, blue: 0.48, alpha: 1)
        case .bronzium: return UIColor(red: 0.82, green: 0.55, blue: 0.26, alpha: 1)
        case .silverium: return UIColor(red: 0.85, green: 0.87, blue: 0.92, alpha: 1)
        case .goldium: return UIColor(red: 1.00, green: 0.83, blue: 0.18, alpha: 1)
        case .platinum: return UIColor(red: 0.92, green: 0.96, blue: 1.00, alpha: 1)
        case .einsteinium: return UIColor(red: 0.36, green: 1.00, blue: 0.44, alpha: 1)
        case .emerald: return UIColor(red: 0.10, green: 0.88, blue: 0.45, alpha: 1)
        case .ruby: return UIColor(red: 0.94, green: 0.16, blue: 0.26, alpha: 1)
        case .diamond: return UIColor(red: 0.72, green: 0.94, blue: 1.00, alpha: 1)
        case .amazonite: return UIColor(red: 0.18, green: 0.86, blue: 0.90, alpha: 1)
        case .dinosaurBones: return UIColor(red: 0.93, green: 0.90, blue: 0.79, alpha: 1)
        case .religiousArtifact: return UIColor(red: 0.90, green: 0.76, blue: 0.42, alpha: 1)
        case .martianSkeleton: return UIColor(red: 0.58, green: 0.87, blue: 0.96, alpha: 1)
        }
    }

    /// Picks an ore for a dirt tile at the given depth, or nil for plain dirt.
    static func roll(depth: Double, generator: inout SeededGenerator) -> OreKind? {
        guard depth > 20 else { return nil }
        let oreChance = min(0.30, 0.07 + depth / 24_000.0)
        guard generator.nextUnit() < oreChance else { return nil }

        let candidates = OreKind.allCases.filter { $0.depthBand.contains(depth) }
        guard !candidates.isEmpty else { return nil }

        // Deeper finds keep their full weight, shallow ones are faded out at the
        // top of their band so that ore variety slides with depth.
        var totalWeight = 0.0
        var weights: [(OreKind, Double)] = []
        for ore in candidates {
            let band = ore.depthBand
            let fadeIn = min(1.0, (depth - band.lowerBound) / 260.0)
            let weight = ore.spawnWeight * max(0.05, fadeIn)
            weights.append((ore, weight))
            totalWeight += weight
        }
        guard totalWeight > 0 else { return nil }
        var pick = generator.nextUnit() * totalWeight
        for (ore, weight) in weights {
            pick -= weight
            if pick <= 0 { return ore }
        }
        return weights.last?.0
    }
}

// MARK: - Deterministic random generator

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }

    mutating func nextInt(upperBound: Int) -> Int {
        guard upperBound > 0 else { return 0 }
        return Int(next() % UInt64(upperBound))
    }
}

// MARK: - Upgrades

enum UpgradeCategory: String, Codable, CaseIterable, Identifiable {
    case drill
    case hull
    case engine
    case fuelTank
    case radiator
    case cargoBay

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .drill: return "Drill"
        case .hull: return "Hull"
        case .engine: return "Engine"
        case .fuelTank: return "Fuel Tank"
        case .radiator: return "Radiator"
        case .cargoBay: return "Cargo Bay"
        }
    }

    var symbolName: String {
        switch self {
        case .drill: return "screwdriver"
        case .hull: return "shield.lefthalf.filled"
        case .engine: return "engine.combustion"
        case .fuelTank: return "fuelpump"
        case .radiator: return "thermometer.snowflake"
        case .cargoBay: return "shippingbox"
        }
    }

    /// Price for the stock part plus the six upgrade tiers.
    var prices: [Int] {
        switch self {
        case .drill: return [0, 1_000, 3_000, 8_000, 20_000, 50_000, 120_000]
        case .hull: return [0, 1_200, 3_600, 9_000, 24_000, 60_000, 140_000]
        case .engine: return [0, 1_400, 4_000, 10_000, 26_000, 64_000, 150_000]
        case .fuelTank: return [0, 900, 2_600, 7_000, 18_000, 46_000, 110_000]
        case .radiator: return [0, 1_600, 4_600, 11_500, 30_000, 72_000, 170_000]
        case .cargoBay: return [0, 1_100, 3_200, 8_500, 22_000, 55_000, 130_000]
        }
    }

    /// The statistic for each tier, aligned with `prices`.
    var values: [Double] {
        switch self {
        case .drill: return [1.0, 1.35, 1.8, 2.4, 3.2, 4.3, 5.8]
        case .hull: return [100, 150, 220, 320, 460, 650, 900]
        case .engine: return [210, 250, 300, 355, 415, 480, 560]
        case .fuelTank: return [100, 170, 260, 400, 640, 1_000, 1_500]
        case .radiator: return [40, 54, 70, 88, 108, 126, 148]
        case .cargoBay: return [100, 200, 350, 550, 800, 1_200, 1_800]
        }
    }

    var unit: String {
        switch self {
        case .drill: return "x"
        case .hull: return "hp"
        case .engine: return "km/h"
        case .fuelTank: return "L"
        case .radiator: return "°C"
        case .cargoBay: return "lbs"
        }
    }

    var detail: String {
        switch self {
        case .drill: return "Drills through rock faster."
        case .hull: return "Survives harder impacts and blasts."
        case .engine: return "Higher top speed in the tunnels."
        case .fuelTank: return "Carries more fuel per trip."
        case .radiator: return "Tolerates deeper, hotter rock."
        case .cargoBay: return "Hauls more ore before selling."
        }
    }

    func value(forTier tier: Int) -> Double {
        values[min(max(tier, 0), values.count - 1)]
    }

    func price(forTier tier: Int) -> Int {
        prices[min(max(tier, 0), prices.count - 1)]
    }

    static let maxTier = 6

    func formattedValue(tier: Int) -> String {
        let v = value(forTier: tier)
        if self == .drill { return String(format: "%.2fx", v) }
        return "\(Int(v)) \(unit)"
    }
}

// MARK: - Consumables

enum ConsumableKind: String, Codable, CaseIterable, Identifiable {
    case dynamite
    case plasticExplosive
    case reserveFuel
    case hullRepair
    case teleporter

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dynamite: return "Dynamite"
        case .plasticExplosive: return "Plastic Explosives"
        case .reserveFuel: return "Reserve Fuel Tank"
        case .hullRepair: return "Hull Repair Nanobots"
        case .teleporter: return "Quantum Teleporter"
        }
    }

    var shortLabel: String {
        switch self {
        case .dynamite: return "DYN"
        case .plasticExplosive: return "C4"
        case .reserveFuel: return "FUEL"
        case .hullRepair: return "REP"
        case .teleporter: return "WARP"
        }
    }

    var symbolName: String {
        switch self {
        case .dynamite: return "flame.fill"
        case .plasticExplosive: return "burst.fill"
        case .reserveFuel: return "drop.fill"
        case .hullRepair: return "wrench.and.screwdriver.fill"
        case .teleporter: return "arrow.up.to.line"
        }
    }

    var price: Int {
        switch self {
        case .dynamite: return 500
        case .plasticExplosive: return 1_500
        case .reserveFuel: return 800
        case .hullRepair: return 1_200
        case .teleporter: return 2_500
        }
    }

    var detail: String {
        switch self {
        case .dynamite: return "Blasts a pocket in the rock around the pod."
        case .plasticExplosive: return "A far bigger blast that clears hard rock."
        case .reserveFuel: return "Pours 300 units of emergency fuel into the tank."
        case .hullRepair: return "Patches 60 points of hull damage on the spot."
        case .teleporter: return "Warps the pod and its cargo back to the surface."
        }
    }

    var tint: UIColor {
        switch self {
        case .dynamite: return UIColor(red: 0.95, green: 0.42, blue: 0.20, alpha: 1)
        case .plasticExplosive: return UIColor(red: 0.90, green: 0.25, blue: 0.28, alpha: 1)
        case .reserveFuel: return UIColor(red: 0.30, green: 0.75, blue: 0.95, alpha: 1)
        case .hullRepair: return UIColor(red: 0.45, green: 0.85, blue: 0.45, alpha: 1)
        case .teleporter: return UIColor(red: 0.68, green: 0.45, blue: 0.98, alpha: 1)
        }
    }
}

// MARK: - Surface buildings

enum BuildingKind: String, Codable, CaseIterable, Identifiable {
    case fuelStation
    case mineralProcessor
    case junkShop
    case upgradeShop

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fuelStation: return "Fuel Station"
        case .mineralProcessor: return "Mineral Processor"
        case .junkShop: return "Junk Shop"
        case .upgradeShop: return "Upgrade Shop"
        }
    }

    var tagline: String {
        switch self {
        case .fuelStation: return "Refill the tank"
        case .mineralProcessor: return "Sell ore, cash out"
        case .junkShop: return "Repairs & consumables"
        case .upgradeShop: return "Upgrade the pod"
        }
    }

    var symbolName: String {
        switch self {
        case .fuelStation: return "fuelpump.fill"
        case .mineralProcessor: return "building.2.fill"
        case .junkShop: return "cart.fill"
        case .upgradeShop: return "wrench.adjustable.fill"
        }
    }

    var tint: UIColor {
        switch self {
        case .fuelStation: return UIColor(red: 0.25, green: 0.66, blue: 0.90, alpha: 1)
        case .mineralProcessor: return UIColor(red: 0.88, green: 0.66, blue: 0.24, alpha: 1)
        case .junkShop: return UIColor(red: 0.80, green: 0.36, blue: 0.30, alpha: 1)
        case .upgradeShop: return UIColor(red: 0.42, green: 0.80, blue: 0.55, alpha: 1)
        }
    }

    /// Column of the building on the surface.
    var column: Int {
        switch self {
        case .fuelStation: return 5
        case .mineralProcessor: return 13
        case .junkShop: return 26
        case .upgradeShop: return 34
        }
    }
}

// MARK: - Transmissions

struct Transmission: Identifiable, Equatable {
    let id: Int
    let depth: Double
    let message: String
}

enum Transmissions {
    static let all: [Transmission] = [
        Transmission(id: 0, depth: 600, message: """
        Welcome to Mars, miner. I am Mr. Natas. I own this planet, the drill you are sitting in, and apparently the air you breathe.

        Keep digging. The deeper you go, the richer the ore. I will be watching.
        """),
        Transmission(id: 1, depth: 1_400, message: """
        Not bad. You have found Bronzium. A word of advice: spend your ore on a better drill before the rock gets serious.

        And stay away from the gas pockets. They are... expensive.
        """),
        Transmission(id: 2, depth: 2_400, message: """
        You are past two thousand feet. Impressive. Down here the rock remembers things, miner.

        My sensors say something is buried below the three thousand foot line. Something that is mine.
        """),
        Transmission(id: 3, depth: 3_600, message: """
        Those bones you may have seen belong to a race that dug before you. They dug too deep and they did not stop digging.

        You should keep going. I am curious about what you will do.
        """),
        Transmission(id: 4, depth: 4_800, message: """
        Lava at this depth is not a hazard, miner. It is a bill. Your hull is paying it right now.

        Upgrade your radiator or turn back. I do not mind either way.
        """),
        Transmission(id: 5, depth: 6_000, message: """
        Almost there. Nine hundred feet of hard rock between you and the floor of my mine.

        Whatever you find down there, remember: it was never yours.
        """),
        Transmission(id: 6, depth: 6_850, message: """
        So you made it. The Martian skeletons below guard the last of the Amazonite.

        Come down and face me, miner. Or turn around and live with what you did not take.
        """)
    ]
}

// MARK: - Final boss

enum Boss {
    static let health: Double = 140
    static let bounty: Int = 250_000
    static let contactDamage: Double = 18
    static let chamberRow: Int = 336
    static let chamberHeightRows: Int = 12
}

// MARK: - Physics tuning

enum Tuning {
    static let gravity: CGFloat = 620
    static let thrustUp: CGFloat = 1_050
    static let thrustSide: CGFloat = 900
    static let drag: CGFloat = 0.90
    static let fallDamageSpeed: CGFloat = 420
    static let fallDamageScale: Double = 0.10
    static let drillFuelPerSecond: Double = 1.1
    static let thrustFuelPerSecond: Double = 1.4
    static let idleFuelPerSecond: Double = 0.25
    static let maxRise: CGFloat = 340
    static let maxFall: CGFloat = 560
    static let podHalfWidth: CGFloat = 12
    static let podHalfHeight: CGFloat = 12
}
