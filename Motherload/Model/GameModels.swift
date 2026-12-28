//
//  GameModels.swift
//  Motherload
//
//  Authentic data tables: ores, artifacts, upgrades, consumables, buildings
//  and the transmissions leading to the final confrontation.
//

import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

// MARK: - World geometry

enum World {
    /// Size of one grid cell in points.
    static let tile: CGFloat = 30
    /// How many cells wide the mine is.
    static let cols: Int = 36
    /// Rows of sky above the surface grass row.
    static let surfaceRow: Int = 5
    /// Feet of depth represented by one cell: the original mine is 10,000 feet.
    static let feetPerTile: CGFloat = 10_000.0 / 600.0
    /// Deepest point of the mine.
    static let maxFeet: Double = 10_000
    /// The stalactite row that hangs over the boss hall.
    static let stalactiteRow: Int = 588
    /// The opening in the hall's stalactite ceiling, on the right side of the
    /// mine, where the pod drops into the guardian's hall.
    static let bossEntrance: ClosedRange<Int> = 30...31
    /// The row of souls under the boss hall.
    static let soulsRow: Int = 595
    /// Row where the floor of the world, the original's darkness, begins.
    static let bedrockRow: Int = 596
    /// Total rows, including the bedrock floor.
    static let rows: Int = 600

    static var widthPoints: CGFloat { CGFloat(cols) * tile }
    static var heightPoints: CGFloat { CGFloat(rows) * tile }

    /// Top edge (in scene coordinates) of a row. Row 0 is the top of the sky.
    static func yTop(forRow row: Int) -> CGFloat { -CGFloat(row) * tile }

    static func row(forY y: CGFloat) -> Int { Int(floor(-y / tile)) }
    static func col(forX x: CGFloat) -> Int { Int(floor(x / tile)) }

    /// Depth in feet below the surface grass row.
    static func feet(forY y: CGFloat) -> Double {
        max(0, (Double(-y / tile) - Double(surfaceRow)) * Double(feetPerTile))
    }

    static func feet(forRow row: Int) -> Double {
        max(0, (Double(row) + 0.5 - Double(surfaceRow)) * Double(feetPerTile))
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
    case stalactite = 7
    case souls = 8

    var isSolid: Bool { self != .empty }

    var drillable: Bool {
        switch self {
        case .dirt, .hardRock, .gas, .lava: return true
        case .empty, .boulder, .bedrock, .stalactite, .souls: return false
        }
    }

    var hardness: CGFloat {
        switch self {
        case .dirt: return 1.0
        case .hardRock: return 2.6
        case .gas: return 0.55
        case .lava: return 1.7
        case .boulder, .bedrock, .stalactite, .souls, .empty: return 999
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
    case treasure
    case martianSkeleton
    case religiousArtifact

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
        case .treasure: return "Treasure"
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
        case .ruby: return 20_000
        case .diamond: return 100_000
        case .amazonite: return 500_000
        case .dinosaurBones: return 5_000
        case .treasure: return 12_500
        case .religiousArtifact: return 50_000
        case .martianSkeleton: return 20_000
        }
    }

    /// Cargo weight of one unit.
    var weight: Int {
        switch self {
        case .ironium, .bronzium, .silverium: return 1
        case .goldium: return 2
        case .platinum: return 3
        case .einsteinium: return 4
        case .emerald: return 6
        case .ruby: return 8
        case .diamond: return 10
        case .amazonite: return 12
        case .dinosaurBones, .treasure, .religiousArtifact, .martianSkeleton: return 1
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
        case .treasure: return 1_000...7_000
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
        case .treasure: return 1.1
        case .religiousArtifact: return 1.4
        case .martianSkeleton: return 0.9
        }
    }

    var isArtifact: Bool {
        switch self {
        case .dinosaurBones, .treasure, .religiousArtifact, .martianSkeleton: return true
        default: return false
        }
    }

    /// Only the rarer ores found well below the surface catch the light in
    /// the rock: the pale glints in the walls run on these finds alone.
    var glintsInRock: Bool {
        depthBand.lowerBound >= 1_400 && spawnWeight <= 20
    }

#if canImport(UIKit)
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
        case .treasure: return UIColor(red: 0.95, green: 0.78, blue: 0.30, alpha: 1)
        case .religiousArtifact: return UIColor(red: 0.90, green: 0.76, blue: 0.42, alpha: 1)
        case .martianSkeleton: return UIColor(red: 0.58, green: 0.87, blue: 0.96, alpha: 1)
        }
    }
#endif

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

    /// Names of the tiers in the original upgrade shop, stock part first.
    var names: [String] {
        switch self {
        case .drill: return ["Stock Drill", "Silvide Drill", "Goldium Drill", "Emerald Drill",
                              "Ruby Drill", "Diamond Drill", "Amazonite Drill"]
        case .hull: return ["Stock Hull", "Ironium Hull", "Bronzium Hull", "Steel Hull",
                             "Platinium Hull", "Einsteinium Hull", "Energy-Shielded Hull"]
        case .engine: return ["Stock Engine", "V4 1600 cc", "V4 2.0 Ltr Turbo", "V6 3.8 Ltr",
                              "V8 Supercharged 5.0 Ltr", "V12 6.0 Ltr", "V16 Jag Engine"]
        case .fuelTank: return ["Micro Tank", "Medium Tank", "Huge Tank", "Gigantic Tank",
                                "Titanic Tank", "Leviathan Tank", "Liquid Compression Tank"]
        case .radiator: return ["Stock Fan", "Dual Fans", "Single Turbine", "Dual Turbines",
                                "Puron Cooling", "Tri-Turbine Freon Array"]
        case .cargoBay: return ["Micro Bay", "Medium Bay", "Huge Bay", "Gigantic Bay",
                                "Titanic Bay", "Leviathan Bay"]
        }
    }

    /// Price of each tier in the original upgrade shop.
    var prices: [Int] {
        switch self {
        case .drill, .hull, .engine, .fuelTank: return [0, 750, 2_000, 5_000, 20_000, 100_000, 500_000]
        case .radiator: return [0, 2_000, 5_000, 20_000, 100_000, 500_000]
        case .cargoBay: return [0, 750, 2_000, 5_000, 20_000, 100_000]
        }
    }

    /// The statistic for each tier, as the original upgrade shop gives it.
    var values: [Double] {
        switch self {
        case .drill: return [2, 2.8, 4, 5, 7, 9.5, 12]
        case .hull: return [10, 17, 30, 50, 80, 120, 180]
        case .engine: return [6, 6.4, 6.8, 7.2, 7.6, 8, 8.4]
        case .fuelTank: return [10, 15, 25, 40, 60, 100, 150]
        case .radiator: return [0, 0.1, 0.25, 0.4, 0.6, 0.8]
        case .cargoBay: return [7, 15, 25, 40, 70, 120]
        }
    }

    var unit: String {
        switch self {
        case .drill: return "x"
        case .hull: return "hp"
        case .engine: return "tiles/s"
        case .fuelTank: return "L"
        case .radiator: return "lava guard"
        case .cargoBay: return "units"
        }
    }

    var detail: String {
        switch self {
        case .drill: return "Drills through the ground faster."
        case .hull: return "Takes more damage before it breaches."
        case .engine: return "Faster sideways and upward."
        case .fuelTank: return "Carries more fuel per trip."
        case .radiator: return "Takes less damage from lava."
        case .cargoBay: return "Hauls more ore before selling."
        }
    }

    func value(forTier tier: Int) -> Double {
        values[min(max(tier, 0), values.count - 1)]
    }

    func price(forTier tier: Int) -> Int {
        prices[min(max(tier, 0), prices.count - 1)]
    }

    /// The name of a tier, stock part first.
    func name(forTier tier: Int) -> String {
        names[min(max(tier, 0), names.count - 1)]
    }

    /// The top tier, which differs between the parts as in the original shop.
    var maxTier: Int { prices.count - 1 }

    func formattedValue(tier: Int) -> String {
        let v = value(forTier: tier)
        switch self {
        case .drill: return String(format: "%.2fx", v)
        case .radiator: return "\(Int((v * 100).rounded()))% \(unit)"
        default:
            if v == v.rounded() { return "\(Int(v)) \(unit)" }
            return String(format: "%.1f %@", v, unit)
        }
    }
}

// MARK: - Consumables

enum ConsumableKind: String, Codable, CaseIterable, Identifiable {
    case dynamite
    case plasticExplosive
    case reserveFuel
    case hullRepair
    case teleporter
    case quantumTeleporter

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .dynamite: return "Dynamite"
        case .plasticExplosive: return "Plastic Explosives"
        case .reserveFuel: return "Reserve Fuel Tank"
        case .hullRepair: return "Hull Repair Nanobots"
        case .teleporter: return "Matter Transmitter"
        case .quantumTeleporter: return "Quantum Teleporter"
        }
    }

    var shortLabel: String {
        switch self {
        case .dynamite: return "DYN"
        case .plasticExplosive: return "C4"
        case .reserveFuel: return "FUEL"
        case .hullRepair: return "REP"
        case .teleporter: return "MAT"
        case .quantumTeleporter: return "QTM"
        }
    }

    var symbolName: String {
        switch self {
        case .dynamite: return "flame.fill"
        case .plasticExplosive: return "burst.fill"
        case .reserveFuel: return "drop.fill"
        case .hullRepair: return "wrench.and.screwdriver.fill"
        case .teleporter: return "arrow.up.to.line"
        case .quantumTeleporter: return "shuffle"
        }
    }

    var price: Int {
        switch self {
        case .dynamite: return 2_000
        case .plasticExplosive: return 5_000
        case .reserveFuel: return 2_000
        case .hullRepair: return 7_500
        case .teleporter: return 10_000
        case .quantumTeleporter: return 2_000
        }
    }

    var detail: String {
        switch self {
        case .dynamite: return "Blasts clear a small area around your pod."
        case .plasticExplosive: return "Creates an enormous explosion, clearing a large area around your pod."
        case .reserveFuel: return "Portable backup - refills up to 25 Liters instantaneously."
        case .hullRepair: return "Repairs a maximum of 30 Damage anytime, anywhere."
        case .teleporter: return "Safely and accurately returns you above ground."
        case .quantumTeleporter: return "Teleports you somewhere above surface level. (results may vary)"
        }
    }

#if canImport(UIKit)
    var tint: UIColor {
        switch self {
        case .dynamite: return UIColor(red: 0.95, green: 0.42, blue: 0.20, alpha: 1)
        case .plasticExplosive: return UIColor(red: 0.90, green: 0.25, blue: 0.28, alpha: 1)
        case .reserveFuel: return UIColor(red: 0.30, green: 0.75, blue: 0.95, alpha: 1)
        case .hullRepair: return UIColor(red: 0.45, green: 0.85, blue: 0.45, alpha: 1)
        case .teleporter: return UIColor(red: 0.40, green: 0.80, blue: 0.62, alpha: 1)
        case .quantumTeleporter: return UIColor(red: 0.68, green: 0.45, blue: 0.98, alpha: 1)
        }
    }
#endif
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

#if canImport(UIKit)
    var tint: UIColor {
        switch self {
        case .fuelStation: return UIColor(red: 0.25, green: 0.66, blue: 0.90, alpha: 1)
        case .mineralProcessor: return UIColor(red: 0.88, green: 0.66, blue: 0.24, alpha: 1)
        case .junkShop: return UIColor(red: 0.80, green: 0.36, blue: 0.30, alpha: 1)
        case .upgradeShop: return UIColor(red: 0.42, green: 0.80, blue: 0.55, alpha: 1)
        }
    }
#endif

    /// Column of the building on the surface, at the original game's shops:
    /// the fuel station and the processor pair on the left, the junk shop and
    /// the upgrader pair on the right, each pair close enough to see both at
    /// once and spread apart from the other pair so no building or pad touches
    /// or overlaps its neighbour, with clear grass and soil between them.
    var column: CGFloat {
        switch self {
        case .fuelStation: return 3.14
        case .mineralProcessor: return 10.94
        case .junkShop: return 22.38
        case .upgradeShop: return 30.97
        }
    }
}

// MARK: - Transmissions

struct Transmission: Identifiable, Equatable {
    let id: Int
    let depth: Double
    let speaker: String
    /// Bundled picture of the speaker: `dialog_natas`, `dialog_miner` or `dialog_static`.
    let picture: String
    let message: String
    /// The money Mr. Natas wires over when this transmission closes, as the
    /// original's intercom pays out the bonus at 500, 1000 and 3500 feet.
    var bonus: Int = 0
}

enum Transmissions {
    /// Below this depth in feet the core's vibrations garble the radio: the
    /// call opens on a burst of static, the speaker and portrait break up and
    /// the print-out skips a beat now and then.
    static let interferenceDepth: Double = 6_000

    /// The transmissions of the original game, in order, at depths scaled from
    /// its 10,000 foot mine to this mine's 7,000 feet. Mr. Natas owns the mine;
    /// the other two come from miners who did not make it out.
    static let all: [Transmission] = [
        Transmission(id: 0, depth: 0, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        Your pod is fuelled up and ready to go!  The fuel station is over to the left whenever you need to top up the tank.

        It's been almost impossible to hire decent miners on Mars since all the strange activity started happening around here.  That's why we're willing to pay you at a premium for your services!

        I've given you a basic mining machine to get started with.  Unfortunately, you'll be on your own from this point onward, as the settlers who were lucky enough to escape with their lives have fled to safety.  However, all of the shops here have been computerized, so you'll still be able to sell your minerals, fuel up, upgrade your pod, and buy special items.

        Remember - your job is to collect minerals and bring them back to the surface for processing.  The deeper you dig, the more valuable the minerals you'll encounter.

        Keep an eye on your fuel - Good Luck!
        """),
        Transmission(id: 1, depth: 500, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        Good!  I see you're adapting well to the Martian soil!

        Here's a little something to help you on your way.
        """, bonus: 1_000),
        Transmission(id: 2, depth: 1_000, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        Congratulations on reaching a depth of 1000 ft!  I've wired you a bonus for your excellent work.

        We're picking up some heavy vibrations from the planet core - They seem to be causing some earthquakes.  They also seem to be causing some garbled and misdirected transmissions - just ignore them.

        Keep up the good work!
        """, bonus: 3_000),
        Transmission(id: 3, depth: 1_750, speaker: "Unidentified Source", picture: "dialog_static", message: """

        The eyes... oh my god, THE EYES!!!
        """),
        Transmission(id: 4, depth: 2_100, speaker: "Martian Digging Pod #3422-2", picture: "dialog_miner", message: """
        I'm suprised to find another signal around here... I'm the only miner who hasn't disappeared in the past three years.  Next week, I finally get to retire, wealthy, to the moons of jupiter with my wife and three daughters.
        """),
        Transmission(id: 5, depth: 2_500, speaker: "Unidentified Source", picture: "dialog_static", message: """
        Is anyone there?!  I need help badly!!  I can't feel my legs - Oh god, he's coming back..

        OH NO!! PLEASE HELP ME!!! AAAHHHHGGGK!.
        """),
        Transmission(id: 6, depth: 3_100, speaker: "Martian Digging Pod #3422-2", picture: "dialog_miner", message: """
        How are you making out, kid? I know you're new here, so I though I'd give you a tip; make sure you don't neglect your radiator.  I ran into a Lava pocket a few moments ago, but my twin turbines dissipated the heat amazingly and my hull was barely damaged - Probably saved my life.
        """),
        Transmission(id: 7, depth: 3_500, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        Once again, congratulations!  You've made it farther than even I anticipated...

        Anyways, I've sent you another bonus. One more thing - Your altimeter is only rated for a depth of around 6000 ft.  After that, you'll need to turn back. Really - it's just too dangerous.
        """, bonus: 25_000),
        Transmission(id: 8, depth: 4_100, speaker: "Martian Digging Pod #3422-2", picture: "dialog_miner", message: """
        Trapped... in a crevasse.

        Earthquake damaged my drill and I'm out fuel.

        This will probably be my last transmission.

        Tell my kids.. I love them.. I-

        what? YOU!?? what are you doing dow-AAARGH!
        """),
        Transmission(id: 9, depth: 4_500, speaker: "Martian Digging Pod #10043", picture: "dialog_static", message: """
        Oh BABY!!! THIS IS IT!!! I HIT THE MOTHERLOAD!!!!! I'm rich, I'm FILTHY rich!!

        Hey, what the!??  NO!   IT CAN'T BE!!!!  OH GOD!!
        """),
        Transmission(id: 10, depth: 6_200, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        You are violating the terms of your employment!  Turn back immediately!
        """),
        Transmission(id: 11, depth: 7_000, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        Return to the surface immediately or you'll be terminated... er... as in fired!
        """),
        Transmission(id: 12, depth: 9_742, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        HAHAHA!! YOU FOOL!!!

        I told you to turn back... now I have no choice but to kill you.  You've served my factories well, but I think I'll take my machine, my money, and your pathetic life now.

        SEE YOU IN HELL!!!
        """),
        Transmission(id: 13, depth: 9_790, speaker: "Mr. Natas", picture: "dialog_natas", message: """
        MWAHAHAHA!  Imbecile!!

        You really think you can defeat me?

        I am the master of all EVIL!

        BEHOLD MY TRUE FORM!!!
        """),
    ]
}

// MARK: - Final boss

enum Boss {
    /// Health of Mr. Natas and then of his true form: the first stage is the
    /// shorter half and the true form is the real wall of the fight.
    static let firstFormHealth: Double = 240
    static let trueFormHealth: Double = 360
    static let bounty: Int = 250_000
    /// Bumping into the guardian hurts less than its blows but knocks the
    /// pod away, and it cannot land again for a moment.
    static let contactDamage: Double = 10
    static let contactCooldown: Double = 1.35
    static let stickDamage: Double = 20
    static let laserDamage: Double = 15
    static let armDamage: Double = 22
    static let fireballDamage: Double = 15
    /// One bite of the drill into the guardian: the stock drill bites for 16
    /// and each fitted drill adds 4 more, with a cooldown between bites, so a
    /// better drill wins faster without tearing a stage down in a second.
    static let ramCooldown: Double = 0.85
    static func ramDamage(drillTier: Int) -> Double {
        let tier = min(max(drillTier, 0), 6)
        return 16 + Double(tier) * 4
    }
    /// The boss hall is the original's blank rows under the stalactites.
    static let chamberRow: Int = 589
    static let chamberHeightRows: Int = 6
}

// MARK: - Sky

enum Sky {
    /// Seconds for one full day and night on the surface.
    static let dayLength: Double = 240
    /// The share of the cycle the sun spends above the surface.
    static let daylight: Double = 0.62
}

// MARK: - Physics tuning

enum Tuning {
    /// Nine and a half tiles per second squared, the original's gravity.
    static let gravity: CGFloat = 294
    static let thrustUp: CGFloat = 900
    static let thrustSide: CGFloat = 900
    static let drag: CGFloat = 0.90
    /// Falling faster than seven tiles a second hurts on landing.
    static let fallDamageSpeed: CGFloat = 210
    static let drillFuelPerSecond: Double = 0.33
    static let thrustFuelPerSecond: Double = 0.16
    static let idleFuelPerSecond: Double = 0.08
    static let maxRise: CGFloat = 252
    static let maxFall: CGFloat = 600
    /// Half of the pod sprite's collision box: it matches the body of the
    /// two-tile pod sprite but stays inside one tile, so the pod still fits
    /// the single-tile tunnels it digs and never jams on their walls.
    static let podHalfWidth: CGFloat = 13
    static let podHalfHeight: CGFloat = 13
    /// How hard the stick has to push sideways, and how level it must stay,
    /// before the pod cuts sideways into rock: a gentle sideways nudge just
    /// flies the pod, so moving along a tunnel does not turn into digging. A
    /// firm, nearly level push cuts, and the touch stick turns amber to show
    /// the drill will bite. Pushing down harder than `sideDrillDown` digs
    /// downward instead, which always keeps priority.
    static let sideDrillPush: CGFloat = 0.85
    static let sideDrillLevel: CGFloat = 0.38
    static let sideDrillDown: CGFloat = 0.28
    /// At the surface the pod digs down only on a deliberate downward push:
    /// the stick has to pass this depth and point steeper down than sideways,
    /// so steering left and right along the ground never digs an accidental
    /// hole.
    static let surfaceDrillDown: CGFloat = 0.5
    static let surfaceDrillSlope: CGFloat = 0.8
    /// How close the pod's centre must sit to its row's centre line before
    /// the drill can bite a wall beside it: only a flat face lined up with
    /// the pod is cut, not an uneven ledge it happens to fly past.
    static let sideDrillAlign: CGFloat = 5
    /// The depth in feet below which the core's vibrations can shake the mine.
    static let quakeDepth: Double = 1_500
}
