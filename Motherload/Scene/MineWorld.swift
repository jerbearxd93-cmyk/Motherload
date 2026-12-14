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

    /// Removes any tile except air and bedrock (explosives use this). Returns the removed tile.
    func clear(col: Int, row: Int) -> Tile? {
        guard col >= 0, col < World.cols, row >= 0, row < World.rows else { return nil }
        let index = MineWorld.index(col: col, row: row)
        let cell = tiles[index]
        guard cell.kind != .empty, cell.kind != .bedrock else { return nil }
        tiles[index] = Tile(kind: .empty)
        mined.insert(index)
        return cell
    }

    // MARK: - Generation

    private static func generate(seed: UInt64) -> [Tile] {
        var rng = SeededGenerator(seed: seed)
        var grid = [Tile](repeating: Tile(kind: .empty), count: World.cols * World.rows)

        for row in 0..<World.rows {
            let depth = World.feet(forRow: row)
            for col in 0..<World.cols {
                let index = MineWorld.index(col: col, row: row)
                if row >= World.bedrockRow {
                    grid[index] = Tile(kind: .bedrock)
                } else if row == 0 {
                    grid[index] = Tile(kind: .dirt)
                } else {
                    grid[index] = randomTile(depth: depth, rng: &rng)
                }
            }
        }

        // The boss chamber is an open hall at the bottom of the mine.
        for row in Boss.chamberRow..<(Boss.chamberRow + Boss.chamberHeightRows) {
            for col in 0..<World.cols {
                grid[MineWorld.index(col: col, row: row)] = Tile(kind: .empty)
            }
        }
        return grid
    }

    private static func randomTile(depth: Double, rng: inout SeededGenerator) -> Tile {
        let roll = rng.nextUnit()
        var edge = 0.0

        // Open caverns let the pod fly through the mine.
        edge += 0.045
        if roll < edge { return Tile(kind: .empty) }

        edge += depth > 120 ? 0.012 : 0
        if roll < edge { return Tile(kind: .boulder) }

        edge += depth > 300 ? 0.014 : 0
        if roll < edge { return Tile(kind: .gas) }

        edge += depth > 900 ? min(0.03, 0.01 + depth / 300_000) : 0
        if roll < edge { return Tile(kind: .lava) }

        let hardChance = min(0.55, 0.08 + depth / 9_000)
        let kind: TileKind = rng.nextUnit() < hardChance ? .hardRock : .dirt
        let ore = OreKind.roll(depth: depth, generator: &rng)
        return Tile(kind: kind, ore: ore)
    }
}
