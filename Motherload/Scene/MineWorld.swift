//
//  MineWorld.swift
//  Motherload
//
//  The underground grid: seeded generation, tile lookup and the record of
//  every tile the miner has cleared, so a surface save can restore the mine.
//

import Foundation
import CoreGraphics

final class MineWorld {

    let seed: UInt64
    private(set) var tiles: [Tile]
    private(set) var mined: Set<Int>

    init(seed: UInt64, mined: [Int]) {
        self.seed = seed
        self.tiles = MineWorld.generate(seed: seed)
        self.mined = Set(mined.filter { $0 >= 0 && $0 < World.cols * World.rows })
        for index in self.mined {
            tiles[index] = Tile(kind: .empty)
        }
    }

    static func newSeed() -> UInt64 {
        // Kept below 2^48 so it survives the JSON round trip exactly.
        UInt64.random(in: 1...0xFFFF_FFFF_FFFF)
    }

    static func index(col: Int, row: Int) -> Int {
        row * World.cols + col
    }

    var minedList: [Int] { mined.sorted() }

    /// The rows the generator can roll each ore in, over every seed, worked
    /// out from the rolls in `randomTile`: the lucky rolls start at mineral
    /// value 8 (Silverium), so Ironium and Bronzium never roll as rock; a gas
    /// pocket only releases Ironium when a chain bursts it, and gas only
    /// starts rolling from row 401. Each rarer mineral needs the row's roll
    /// range to reach it, and the artifacts need a row past 80. Rows 6..587
    /// are the only rows the mine rolls.
    static func oreRows(_ ore: OreKind) -> ClosedRange<Int>? {
        switch ore {
        case .ironium: return 401...587          // chain-burst gas pockets
        case .bronzium: return nil               // never rolled by the table
        case .silverium, .goldium, .platinum: return 6...587
        case .einsteinium: return 130...587
        case .emerald: return 195...587
        case .ruby: return 260...587
        case .diamond: return 325...587
        case .amazonite: return 390...587
        case .dinosaurBones, .treasure, .martianSkeleton, .religiousArtifact:
            return 81...587
        }
    }

    /// The depths, in feet, where the mine can actually place this ore, or
    /// nil when it cannot appear at all. The range takes in the whole of the
    /// first and last rows so no depth the ore can be met at is left out.
    static func oreDepthRange(_ ore: OreKind) -> ClosedRange<Double>? {
        guard let rows = oreRows(ore) else { return nil }
        let low = floor(World.feet(forY: World.yTop(forRow: rows.lowerBound)))
        let high = ceil(World.feet(forY: World.yTop(forRow: rows.upperBound + 1)))
        return low...high
    }

    // MARK: - Lookup

    /// Tile at a grid position. Outside the mine sideways and below the floor is solid.
    func tile(col: Int, row: Int) -> Tile {
        guard col >= 0, col < World.cols else { return Tile(kind: .bedrock) }
        guard row >= 0 else { return Tile(kind: .empty) }
        guard row < World.rows else { return Tile(kind: .bedrock) }
        return tiles[MineWorld.index(col: col, row: row)]
    }

    func kind(col: Int, row: Int) -> TileKind {
        tile(col: col, row: row).kind
    }

    func isSolid(col: Int, row: Int) -> Bool {
        kind(col: col, row: row).isSolid
    }

    func isDrillable(col: Int, row: Int) -> Bool {
        kind(col: col, row: row).drillable
    }

    // MARK: - Breaking rock

    /// Cuts through a tile the drill can bite. Returns the removed tile, or nil when it is not diggable.
    func drill(col: Int, row: Int) -> Tile? {
        guard isDrillable(col: col, row: row) else { return nil }
        return clear(col: col, row: row)
    }

    /// Removes any tile except air, bedrock and the boss hall's own cavern
    /// walls (the stalactite ceiling and the souls floor), which explosives
    /// cannot blow up. Returns the removed tile.
    func clear(col: Int, row: Int) -> Tile? {
        guard col >= 0, col < World.cols, row >= 0, row < World.rows else { return nil }
        let index = MineWorld.index(col: col, row: row)
        let cell = tiles[index]
        guard cell.kind != .empty, cell.kind != .bedrock,
              cell.kind != .stalactite, cell.kind != .souls else { return nil }
        tiles[index] = Tile(kind: .empty)
        mined.insert(index)
        return cell
    }

    // MARK: - Generation

    /// The original game's level generator: five rows of sky over a grass row,
    /// the mine, a stalactite row, the blank boss hall, a row of souls and the
    /// darkness at the very bottom.
    private static func generate(seed: UInt64) -> [Tile] {
        var rng = SeededGenerator(seed: seed)
        var grid = [Tile](repeating: Tile(kind: .empty), count: World.cols * World.rows)

        for row in 0..<World.rows {
            for col in 0..<World.cols {
                let index = MineWorld.index(col: col, row: row)
                if row < World.surfaceRow {
                    grid[index] = Tile(kind: .empty)
                } else if row == World.surfaceRow {
                    grid[index] = Tile(kind: .dirt)
                } else if row == World.stalactiteRow {
                    // The ceiling over the boss hall leaves an opening on the
                    // right side so the pod can drop down into the hall.
                    grid[index] = World.bossEntrance.contains(col)
                        ? Tile(kind: .empty)
                        : Tile(kind: .stalactite)
                } else if row > World.stalactiteRow, row < World.soulsRow {
                    // The blank rows the original leaves open for the boss hall.
                    grid[index] = Tile(kind: .empty)
                } else if row == World.soulsRow {
                    grid[index] = Tile(kind: .souls)
                } else if row >= World.bedrockRow {
                    grid[index] = Tile(kind: .bedrock)
                } else {
                    grid[index] = randomTile(row: row, rng: &rng)
                }
            }
        }
        return grid
    }

    /// Mostly dirt, one cell in four open, and deeper down rock, lava, gas and
    /// the better minerals, as the original's generator rolls them.
    private static func randomTile(row: Int, rng: inout SeededGenerator) -> Tile {
        var value = 0
        let mineralRate = 65
        let height = Double(World.rows)

        if rng.nextInt(upperBound: 7) == 0 {
            // Lucky: a mineral, a better one the luckier, or a rare find. One
            // cell in seven is ore, so a seam reads as a find.
            if rng.nextInt(upperBound: 5) == 0 {
                if rng.nextInt(upperBound: 5) == 0 {
                    if rng.nextInt(upperBound: 4) == 0 && row > 80 {
                        value = rng.nextInt(upperBound: 4) + 16
                    } else {
                        value = min(rng.nextInt(upperBound: row / mineralRate) + 2 + 8, 15)
                    }
                } else {
                    value = min(rng.nextInt(upperBound: row / mineralRate) + 2 + 7, 15)
                }
            } else {
                value = min(rng.nextInt(upperBound: row / mineralRate) + 2 + 6, 15)
            }
        } else {
            value = rng.nextInt(upperBound: 5) + 1
            if Double(row) * 1.5 > height / 3 {
                let chance = Int(((height - Double(row)) / height) * 15)
                if rng.nextInt(upperBound: chance) == 0 {
                    if Double(row) / 2 * 1.5 > height / 3, rng.nextInt(upperBound: 2) == 0 {
                        if Double(row) / 3 * 1.5 > height / 3, rng.nextInt(upperBound: 2) == 0 {
                            value = 31
                        } else {
                            value = 28 + rng.nextInt(upperBound: 3)
                        }
                    } else {
                        value = 25 + rng.nextInt(upperBound: 3)
                    }
                }
            }
            if rng.nextInt(upperBound: 4) == 0 {
                value = 0
            }
        }
        return makeTile(for: value)
    }

    /// The original's block values: 1-5 dirt, 6-19 minerals and rare finds in
    /// the order of its mineral list, 25-27 rock, 28-30 lava and 31 gas.
    private static func makeTile(for value: Int) -> Tile {
        switch value {
        case 0: return Tile(kind: .empty)
        case 1...5: return Tile(kind: .dirt)
        case 6...19:
            let ores = OreKind.allCases
            return Tile(kind: .dirt, ore: ores[min(ores.count - 1, value - 6)])
        case 25...27: return Tile(kind: .boulder)
        case 28...30: return Tile(kind: .lava)
        case 31: return Tile(kind: .gas)
        default: return Tile(kind: .dirt)
        }
    }
}
