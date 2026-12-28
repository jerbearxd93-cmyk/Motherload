//
//  PixelArtFactory.swift
//  Motherload
//
//  Every sprite is drawn procedurally into a tiny bitmap and scaled up with
//  nearest-neighbour filtering, which gives crisp pixel art with no assets.
//  The original Motherload sprites ship in Motherload/Art and are used instead
//  whenever they are in the bundle: tiles, ores, the pod and its drill, the
//  surface shops, the mother ship and Mr. Natas.
//

import Foundation
import SpriteKit
import UIKit

enum PixelArtFactory {

    private static var cache: [String: SKTexture] = [:]
    private static var framesCache: [String: [SKTexture]] = [:]

    // MARK: - Bundle assets

    /// Looks for a shipped picture under the name the sprite is known by:
    /// `Art/<name>.png`, `Sprites/<name>.png`, or `<name>.png` in the bundle.
    /// Returns nil when the build has no such asset, so the procedural art runs.
    static func bundledImage(_ name: String) -> UIImage? {
        var base = name
        var extensions = ["png"]
        if let dot = base.lastIndex(of: ".") {
            extensions = [String(base[base.index(after: dot)...]).lowercased()]
            base = String(base[..<dot])
        }
        for folder in ["Art", "Sprites"] {
            for ext in extensions {
                if let url = Bundle.main.url(forResource: base, withExtension: ext,
                                             subdirectory: folder),
                   let image = UIImage(contentsOfFile: url.path) {
                    return image
                }
            }
        }
        for ext in extensions {
            if let url = Bundle.main.url(forResource: base, withExtension: ext),
               let image = UIImage(contentsOfFile: url.path) {
                return image
            }
        }
        // Covers asset-catalog and other folder layouts.
        for candidate in ["Art/\(base)", "Sprites/\(base)", base] {
            if let image = UIImage(named: candidate) {
                return image
            }
        }
        return nil
    }

    private static var cropCache: [String: UIImage] = [:]
    private static var surfaceCache: [String: UIImage] = [:]

    /// A rectangle cut out of a bundled picture, in its own pixels: the shop
    /// panels reuse the original's title bands, buttons and screens from the
    /// full shop art they came from.
    static func croppedImage(_ name: String, _ rect: CGRect) -> UIImage? {
        let key = "\(name)|\(Int(rect.minX)),\(Int(rect.minY)),\(Int(rect.width)),\(Int(rect.height))"
        if let cached = cropCache[key] { return cached }
        guard let image = bundledImage(name)?.cgImage else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let cut = rect.intersection(bounds)
        guard !cut.isNull, cut.width >= 1, cut.height >= 1,
              let cropped = image.cropping(to: cut) else { return nil }
        let result = UIImage(cgImage: cropped)
        cropCache[key] = result
        return result
    }

    /// Loads one texture per bundled PNG. The original game keeps every
    /// animation frame in a file of its own, so the frames are listed by name.
    /// Falls back to the procedural texture when the files are missing.
    static func animation(_ names: [String], fallback: SKTexture) -> [SKTexture] {
        let key = names.joined(separator: "|")
        if let cached = framesCache[key] { return cached }

        var textures: [SKTexture] = []
        for name in names {
            guard let image = bundledImage(name) else { continue }
            let frame = SKTexture(image: image)
            frame.filteringMode = .nearest
            textures.append(frame)
        }
        guard !textures.isEmpty else {
            framesCache[key] = [fallback]
            return [fallback]
        }
        framesCache[key] = textures
        return textures
    }

    /// Loads an animation strip (a PNG of equal-width frames laid out left to
    /// right) and cuts it into one texture per frame. Falls back to the
    /// procedural texture when the strip is missing, returning a single frame.
    static func animation(_ name: String, frames: Int, fallback: SKTexture) -> [SKTexture] {
        let key = "\(name)#\(frames)"
        if let cached = framesCache[key] { return cached }

        guard frames > 1, let image = bundledImage(name) else {
            let single = [fallback]
            framesCache[key] = single
            return single
        }

        let size = image.size
        let frameWidth = (size.width * image.scale) / CGFloat(frames)
        let frameHeight = size.height * image.scale
        guard let cgImage = image.cgImage,
              frameWidth >= 1,
              Int(frameWidth) * frames <= cgImage.width else {
            let single = [fallback]
            framesCache[key] = single
            return single
        }

        var textures: [SKTexture] = []
        for index in 0..<frames {
            let rect = CGRect(x: CGFloat(index) * frameWidth, y: 0,
                              width: frameWidth, height: frameHeight)
            guard let cropped = cgImage.cropping(to: rect) else { continue }
            // Wrap the slice back into a UIImage: SKTexture(image:) is the only
            // initialiser that accepts arbitrary crop sizes.
            let frameImage = UIImage(cgImage: cropped, scale: image.scale,
                                     orientation: image.imageOrientation)
            let frame = SKTexture(image: frameImage)
            frame.filteringMode = .nearest
            textures.append(frame)
        }
        guard textures.count == frames else {
            framesCache[key] = [fallback]
            return [fallback]
        }
        framesCache[key] = textures
        return textures
    }

    // MARK: - Generic helpers

    /// Returns a bundle PNG when one exists, otherwise a procedural texture.
    /// Bundle art always keeps nearest-neighbour filtering so pixel art stays crisp.
    static func texture(_ name: String, pixels: Int = 16, draw: (CGContext, Int) -> Void) -> SKTexture {
        if let cached = cache[name] { return cached }

        let texture: SKTexture
        if let image = bundledImage(name) {
            texture = SKTexture(image: image)
        } else {
            texture = render(pixels: pixels, draw: draw)
        }
        texture.filteringMode = .nearest
        cache[name] = texture
        return texture
    }

    private static func render(pixels: Int, draw: (CGContext, Int) -> Void) -> SKTexture {
        let size = CGSize(width: pixels, height: pixels)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.setShouldAntialias(false)
            cg.interpolationQuality = .none
            cg.clear(CGRect(origin: .zero, size: size))
            draw(cg, pixels)
        }
        return SKTexture(image: image)
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }

    private static func fill(_ ctx: CGContext, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UIColor) {
        ctx.setFillColor(color.cgColor)
        ctx.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    /// Deterministic 0..<1 hash so tile detail is stable between launches.
    private static func hash(_ a: Int, _ b: Int, _ salt: Int = 0) -> Double {
        var h = UInt64(bitPattern: Int64(a &* 73_856_093 ^ b &* 19_349_663 ^ salt &* 83_492_791))
        h ^= h >> 33
        h = h &* 0xff51_afd7_ed55_8ccd
        h ^= h >> 29
        return Double(h % 10_000) / 10_000.0
    }

    // MARK: - Terrain

    /// Original dirt has five variants, Dirt1..Dirt5.
    static func dirt(_ variant: Int) -> SKTexture {
        texture("dirt_\(variant % 5)", pixels: 16) { ctx, n in
            let base = [rgb(112, 84, 58), rgb(102, 76, 52), rgb(122, 92, 64)][variant % 3]
            fill(ctx, 0, 0, n, n, base)
            for i in 0..<26 {
                let x = Int(hash(i, variant) * Double(n))
                let y = Int(hash(i, variant, 3) * Double(n))
                let shade = hash(i, variant, 7)
                let color = shade > 0.5
                    ? base.withAlphaComponent(0.35)
                    : rgb(48, 36, 26, 0.45)
                fill(ctx, x, y, shade > 0.85 ? 2 : 1, 1, color)
            }
            // top-lit rim
            fill(ctx, 0, 0, n, 1, rgb(150, 118, 84, 0.30))
        }
    }

    /// The grey rock of the original is Rock1..Rock3.
    static func hardRock(_ variant: Int) -> SKTexture {
        texture("hardrock_\(variant % 3)", pixels: 16) { ctx, n in
            let base = [rgb(74, 74, 82), rgb(66, 66, 74), rgb(82, 82, 92)][variant % 3]
            fill(ctx, 0, 0, n, n, base)
            // angular facets
            for i in 0..<5 {
                let x = Int(hash(i, variant, 11) * 12)
                let y = Int(hash(i, variant, 17) * 12)
                let w = 3 + Int(hash(i, variant, 19) * 4)
                let h = 3 + Int(hash(i, variant, 23) * 4)
                fill(ctx, x, y, w, h, rgb(96, 96, 106, 0.55))
                fill(ctx, x, y + h - 1, w, 1, rgb(48, 48, 56, 0.7))
            }
            fill(ctx, 0, 0, n, 1, rgb(130, 130, 142, 0.25))
        }
    }

    static func boulder(_ variant: Int) -> SKTexture {
        texture("boulder_\(variant % 2)", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(112, 84, 58))
            let body = [rgb(96, 92, 88), rgb(88, 84, 82)][variant % 2]
            // rounded rock made of stacked rows
            let rows: [(Int, Int, Int)] = [(4, 12, 2), (2, 14, 3), (1, 15, 4), (1, 15, 5),
                                           (0, 16, 6), (0, 16, 7), (0, 16, 8), (0, 16, 9),
                                           (1, 15, 10), (1, 15, 11), (2, 14, 12), (4, 12, 13)]
            for (x, w, y) in rows { fill(ctx, x, y, w, 1, body) }
            fill(ctx, 3, 5, 4, 1, rgb(130, 126, 120, 0.9))
            fill(ctx, 3, 6, 2, 1, rgb(130, 126, 120, 0.7))
            fill(ctx, 9, 10, 4, 1, rgb(56, 52, 50, 0.8))
            fill(ctx, 1, 12, 14, 1, rgb(56, 52, 50, 0.6))
        }
    }

    /// The original's stalactites hang over the boss hall, Stalactite1..2.
    static func stalactite(_ variant: Int) -> SKTexture {
        texture("stalactite_\(variant % 2)", pixels: 16) { ctx, n in
            let base = [rgb(112, 84, 58), rgb(102, 76, 52)][variant % 2]
            fill(ctx, 0, 0, n, n, base)
            // earth with rock spikes hanging from the ceiling
            for i in 0..<4 {
                let x = 2 + i * 4
                let depth = 5 + (i % 2) * 3
                fill(ctx, x, 0, 2, depth, rgb(74, 74, 82))
                fill(ctx, x, depth, 1, 2, rgb(96, 96, 106))
            }
            fill(ctx, 0, 0, n, 1, rgb(150, 118, 84, 0.30))
        }
    }

    /// The original's row of souls sits under the boss hall, Souls1..4.
    static func souls(_ variant: Int) -> SKTexture {
        texture("souls_\(variant % 4)", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(64, 24, 28))
            for i in 0..<6 {
                let x = Int(hash(i, variant, 91) * 13)
                let y = Int(hash(i, variant, 97) * 13)
                fill(ctx, x, y, 3, 2, rgb(150, 44, 52, 0.8))
            }
            fill(ctx, 0, 0, n, 2, rgb(110, 32, 40, 0.6))
        }
    }

    static func gas() -> SKTexture {
        texture("gas", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(78, 140, 88, 0.55))
            for i in 0..<9 {
                let x = Int(hash(i, 3, 31) * 13)
                let y = Int(hash(i, 5, 37) * 13)
                fill(ctx, x, y, 3, 2, rgb(150, 230, 150, 0.45))
            }
            fill(ctx, 0, 0, n, 1, rgb(180, 255, 180, 0.35))
        }
    }

    /// Original lava has three variants, Lava1..Lava3.
    static func lava(_ variant: Int = 0) -> SKTexture {
        texture("lava_\(variant % 3)", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(196, 62, 18))
            for i in 0..<10 {
                let x = Int(hash(i, 9, 41) * 13)
                let y = Int(hash(i, 7, 43) * 13)
                fill(ctx, x, y, 3, 2, rgb(255, 158, 42, 0.9))
            }
            fill(ctx, 2, 4, 2, 1, rgb(255, 226, 120))
            fill(ctx, 10, 11, 3, 1, rgb(255, 226, 120))
            fill(ctx, 0, 0, n, 1, rgb(255, 120, 40, 0.5))
        }
    }

    /// The floor of the mine: the original draws its lowest rows as darkness.
    static func bedrock() -> SKTexture {
        texture("bedrock", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(38, 36, 44))
            for i in 0..<12 {
                let x = Int(hash(i, 13, 47) * 14)
                let y = Int(hash(i, 17, 53) * 14)
                fill(ctx, x, y, 2, 2, rgb(58, 54, 66))
            }
            fill(ctx, 0, 0, n, 2, rgb(24, 22, 30))
        }
    }

    /// The backdrop of a dug-out cell. The original picks one of 47 sprites by
    /// which of the eight neighbouring cells are still earth, so tunnels keep
    /// the walls of the ground around them.
    static func tunnel(_ code: Int) -> SKTexture {
        texture("tunnel_\(code)", pixels: 16) { _, _ in
            // Without the bundled tunnel art a dug cell simply stays open.
        }
    }

    /// Which tunnel backdrop the original uses for a given ring of neighbours:
    /// one bit per neighbour, set when that neighbour is still earth, read
    /// clockwise from the top-left corner as the lowest of the eight bits.
    private static let tunnelTiles: [Int] = [
        0, 1, 16, 16, 2, 5, 16, 16, 17, 17, 28, 28, 20, 20, 28, 28,
        19, 27, 29, 29, 19, 27, 29, 29, 40, 40, 42, 42, 40, 40, 42, 42,
        4, 6, 26, 26, 9, 13, 26, 26, 17, 17, 28, 28, 20, 20, 28, 28,
        22, 35, 37, 37, 22, 35, 37, 37, 40, 40, 42, 42, 40, 40, 42, 42,
        18, 23, 41, 41, 24, 34, 41, 41, 31, 31, 43, 43, 38, 38, 43, 43,
        30, 39, 44, 44, 30, 39, 44, 44, 45, 45, 46, 46, 45, 45, 46, 46,
        18, 23, 41, 41, 24, 34, 41, 41, 31, 31, 43, 43, 38, 38, 43, 43,
        30, 39, 44, 44, 30, 39, 44, 44, 45, 45, 46, 46, 45, 45, 46, 46,
        3, 10, 21, 21, 8, 12, 21, 21, 25, 25, 36, 36, 33, 33, 36, 36,
        19, 27, 29, 29, 19, 27, 29, 29, 40, 40, 42, 42, 40, 40, 42, 42,
        7, 14, 32, 32, 11, 15, 32, 32, 25, 25, 36, 36, 33, 33, 36, 36,
        22, 35, 37, 37, 22, 35, 37, 37, 40, 40, 42, 42, 40, 40, 42, 42,
        18, 23, 41, 41, 24, 34, 41, 41, 31, 31, 43, 43, 38, 38, 43, 43,
        30, 39, 44, 44, 30, 39, 44, 44, 45, 45, 46, 46, 45, 45, 46, 46,
        18, 23, 41, 41, 24, 34, 41, 41, 31, 31, 43, 43, 38, 38, 43, 43,
        30, 39, 44, 44, 30, 39, 44, 44, 45, 45, 46, 46, 45, 45, 46, 46,
    ]

    /// Translates the earth bits around a dug cell into the original sprite number.
    static func tunnelTile(_ bits: Int) -> Int {
        tunnelTiles[max(0, min(tunnelTiles.count - 1, bits))]
    }

    /// Fully open air, as used by the boss chamber.
    static func blank() -> SKTexture {
        texture("blank", pixels: 16) { _, _ in
            // Empty by design.
        }
    }

    /// Which way a tile is being cut, for the partially dug sprite.
    enum Cut: String {
        case up, down, left, right
    }

    /// The original shows a tile as hard rock with a hole opening in it once the
    /// drill is halfway through.
    static func halfway(_ cut: Cut) -> SKTexture {
        texture("half_\(cut.rawValue)", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(112, 84, 58))
            let hole = rgb(40, 30, 22, 0.55)
            switch cut {
            case .up: fill(ctx, 3, 0, n - 6, n / 2, hole)
            case .down: fill(ctx, 3, n / 2, n - 6, n / 2, hole)
            case .left: fill(ctx, 0, 3, n / 2, n - 6, hole)
            case .right: fill(ctx, n / 2, 3, n / 2, n - 6, hole)
            }
        }
    }

    // MARK: - Ore

    static func ore(_ kind: OreKind) -> SKTexture {
        texture("ore_\(kind.rawValue)", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(112, 84, 58))
            let color = kind.color
            let highlight = color.lighter(by: 0.28)
            let shadow = color.darker(by: 0.35)

            if kind.isArtifact {
                drawArtifact(ctx, n: n, kind: kind, color: color, highlight: highlight)
                return
            }

            // cluster of chunky gems
            let blobs: [(Int, Int, Int, Int)] = [(3, 3, 5, 4), (8, 2, 4, 5), (4, 8, 6, 4), (10, 8, 3, 4)]
            for (x, y, w, h) in blobs {
                fill(ctx, x, y, w, h, color)
                fill(ctx, x, y, w, 1, highlight)
                fill(ctx, x, y + h - 1, w, 1, shadow)
            }
            fill(ctx, 5, 4, 1, 1, .white.withAlphaComponent(0.85))
            fill(ctx, 10, 3, 1, 1, .white.withAlphaComponent(0.6))
            fill(ctx, 6, 9, 1, 1, .white.withAlphaComponent(0.5))
        }
    }

    private static func drawArtifact(_ ctx: CGContext, n: Int, kind: OreKind,
                                     color: UIColor, highlight: UIColor) {
        switch kind {
        case .dinosaurBones:
            fill(ctx, 3, 3, 2, 10, color)
            fill(ctx, 3, 3, 8, 2, color)
            fill(ctx, 9, 3, 2, 5, color)
            fill(ctx, 3, 11, 10, 2, color)
            fill(ctx, 5, 6, 3, 3, highlight)
            fill(ctx, 11, 9, 3, 2, color)
        case .religiousArtifact:
            fill(ctx, 7, 2, 2, 12, color)
            fill(ctx, 3, 5, 10, 2, color)
            fill(ctx, 4, 2, 8, 1, highlight)
            fill(ctx, 7, 8, 2, 4, highlight)
        case .martianSkeleton:
            fill(ctx, 5, 2, 6, 5, color)
            fill(ctx, 6, 3, 1, 1, UIColor(red: 0.12, green: 0.30, blue: 0.42, alpha: 1))
            fill(ctx, 9, 3, 1, 1, UIColor(red: 0.12, green: 0.30, blue: 0.42, alpha: 1))
            fill(ctx, 7, 7, 2, 6, color)
            fill(ctx, 3, 8, 4, 1, color)
            fill(ctx, 9, 8, 4, 1, color)
            fill(ctx, 5, 13, 2, 1, color)
            fill(ctx, 9, 13, 2, 1, color)
            fill(ctx, 7, 2, 6, 1, highlight)
        default:
            break
        }
    }

    // MARK: - Pod

    /// The pod sprite, with its drill spinning, from the original game.
    static func pod() -> SKTexture {
        texture("pod_0", pixels: 24) { ctx, n in
            fill(ctx, 0, 0, n, n, .clear)
            let body = rgb(214, 162, 58)
            let dark = rgb(150, 104, 28)
            let metal = rgb(196, 200, 212)
            let glass = rgb(96, 186, 224)

            // hull
            fill(ctx, 4, 6, 16, 12, body)
            fill(ctx, 3, 8, 18, 8, body)
            fill(ctx, 2, 10, 20, 4, body)
            fill(ctx, 4, 17, 16, 2, dark)
            // cockpit
            fill(ctx, 8, 8, 8, 6, glass)
            fill(ctx, 9, 9, 3, 2, .white.withAlphaComponent(0.7))
            // drill on the nose, pointing down
            fill(ctx, 10, 18, 4, 3, metal)
            fill(ctx, 11, 21, 2, 2, metal)
            fill(ctx, 9, 19, 1, 1, rgb(120, 124, 136))
            fill(ctx, 14, 19, 1, 1, rgb(120, 124, 136))
            // thrusters on top
            fill(ctx, 6, 3, 3, 3, metal)
            fill(ctx, 15, 3, 3, 3, metal)
            fill(ctx, 7, 2, 1, 1, rgb(255, 140, 60))
            fill(ctx, 16, 2, 1, 1, rgb(255, 140, 60))
            // treads / side lights
            fill(ctx, 2, 11, 1, 2, rgb(255, 96, 72))
            fill(ctx, 21, 11, 1, 2, rgb(255, 96, 72))
        }
    }

    /// The pod flying with its drill spinning: five frames from the original.
    static func podFrames() -> [SKTexture] {
        animation((0..<5).map { "pod_\($0)" }, fallback: pod())
    }

    /// The pod cutting down through the ground: four frames from the original.
    static func drillFrames() -> [SKTexture] {
        animation((0..<4).map { "drill_\($0)" }, fallback: pod())
    }

    /// The drill coming out before the pod cuts down: nine frames.
    static func drillOutFrames() -> [SKTexture] {
        animation((0..<9).map { "drill_out_\($0)" }, fallback: pod())
    }

    /// The pod resting on the ground at the surface: eight frames.
    static func groundFrames() -> [SKTexture] {
        animation((0..<8).map { "ground_\($0)" }, fallback: pod())
    }

    /// The blades opening out as the pod comes to rest: twelve frames.
    static func openFrames() -> [SKTexture] {
        animation((0..<12).map { "open_\($0)" }, fallback: pod())
    }

    /// The blades folding back in before the pod digs. The original's closing
    /// clip is the opening clip's twelve frames run the other way at thirty
    /// frames a second.
    static func closingFrames() -> [SKTexture] {
        let frames = openFrames()
        guard frames.count > 1 else { return frames }
        return Array(frames.reversed())
    }

    // MARK: - Fitted upgrades on the pod

    /// The metal of the original shop's drill tiers, stock drill first: the
    /// silvide, goldium, emerald, ruby, diamond and amazonite drills each cut
    /// in their own ore's colour.
    private static func drillTierMetal(_ tier: Int) -> UIColor {
        switch tier {
        case 1: return rgb(188, 204, 226)
        case 2: return rgb(252, 208, 62)
        case 3: return rgb(44, 218, 118)
        case 4: return rgb(232, 48, 74)
        case 5: return rgb(190, 238, 255)
        default: return rgb(62, 214, 232)
        }
    }

    /// The metal of the original shop's hull tiers, stock hull first: ironium,
    /// bronzium, steel, platinium and einsteinium, then the pale energy of the
    /// shielded top hull.
    private static func hullTierMetal(_ tier: Int) -> UIColor {
        switch tier {
        case 1: return rgb(122, 106, 94)
        case 2: return rgb(198, 134, 72)
        case 3: return rgb(150, 160, 172)
        case 4: return rgb(216, 228, 242)
        case 5: return rgb(104, 232, 130)
        default: return rgb(176, 232, 255)
        }
    }

    /// The tip of the fitted drill, coloured in its tier's metal and drawn on
    /// the pod art's own 70-pixel grid so it sits on the drill's point in
    /// every pod frame. The stock drill shows the pod art's own tip.
    static func podDrillTip(tier: Int) -> SKTexture {
        let clamped = min(max(tier, 1), 6)
        return texture("pod_drill_tip_\(clamped)", pixels: 70) { ctx, _ in
            let metal = drillTierMetal(clamped)
            let light = metal.lighter(by: 0.32)
            let dark = metal.darker(by: 0.42)
            // The blade tapers down to its point as the original drill frames do.
            let rows: [(y: Int, x0: Int, x1: Int)] = [
                (63, 34, 55), (64, 35, 54), (65, 37, 53),
                (66, 39, 51), (67, 42, 48), (68, 44, 47),
            ]
            for (index, row) in rows.enumerated() {
                let width = row.x1 - row.x0 + 1
                fill(ctx, row.x0, row.y, width, 1, metal)
                // Light down the left of the blade, shadow on its right edge
                // and across the shoulders where it meets the pod.
                fill(ctx, row.x0, row.y, max(2, width / 3), 1, light)
                fill(ctx, row.x1 - 1, row.y, 2, 1, dark)
                if index == 0 {
                    fill(ctx, row.x0, row.y, width, 1, dark)
                }
            }
            fill(ctx, 45, 67, 2, 1, .white.withAlphaComponent(0.8))
        }
    }

    /// The heavier plating of the fitted hull: riveted slabs on the pod's
    /// flanks that grow broader tier by tier, a belt across the hull on the
    /// middle tiers and armoured skirts over the treads on the top ones.
    /// Drawn on the pod art's own 70-pixel grid so it hugs the pod in every
    /// frame.
    static func podPlating(tier: Int) -> SKTexture {
        let clamped = min(max(tier, 1), 6)
        return texture("pod_plating_\(clamped)", pixels: 70) { ctx, _ in
            let metal = hullTierMetal(clamped)
            let light = metal.lighter(by: 0.32)
            let dark = metal.darker(by: 0.4)
            let width: Int = [0, 4, 5, 6, 7, 7, 7][clamped]

            func slab(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
                guard x1 >= x0, y1 >= y0 else { return }
                let w = x1 - x0 + 1
                let h = y1 - y0 + 1
                fill(ctx, x0, y0, w, h, metal)
                fill(ctx, x0, y0, w, 1, light)
                fill(ctx, x0, y1, w, 1, dark)
                fill(ctx, x1, y0, 1, h, dark)
                fill(ctx, x0, y0, 1, h, light.withAlphaComponent(0.55))
                // Rivets along the slab on the fuller tiers.
                if clamped >= 3, h >= 5 {
                    for y in [y0 + 2, y1 - 2] {
                        for x in stride(from: x0 + 2,
                                        through: max(x0 + 2, x1 - 2), by: 3) {
                            fill(ctx, x, y, 1, 1, dark)
                        }
                    }
                }
            }

            // The flank plates on either side of the hull.
            slab(25, 38, 25 + width - 1, 45)
            slab(65 - width + 1, 38, 65, 45)
            // A belt across the hull on the middle tiers and up.
            if clamped >= 3 {
                slab(25 + width, 40, 65 - width, 42)
            }
            // Armoured skirts over the treads on the top tiers.
            if clamped >= 5 {
                slab(23, 49, 23 + width - 1, 58)
                slab(67 - width + 1, 49, 67, 58)
            }
        }
    }

    /// The original's three animated explosions: 0 is the dynamite blast, 1 the
    /// bigger C4 blast, 2 the blast that clears the boss hall.
    static func explosionFrames(_ set: Int) -> [SKTexture] {
        switch set {
        case 0: return animation((0..<12).map { "boom_a_\($0)" }, fallback: glow())
        case 1: return animation((0..<9).map { "boom_b_\($0)" }, fallback: glow())
        default: return animation((0..<9).map { "boom_c_\($0)" }, fallback: glow())
        }
    }

    /// The pod breaking up when its hull gives way, seventeen frames.
    static func deathFrames() -> [SKTexture] {
        animation((0..<17).map { "dies_\($0)" }, fallback: pod())
    }

    /// The guardian walking through its hall, ten frames.
    static func bossWalkFrames() -> [SKTexture] {
        animation((0..<10).map { "boss_walk_\($0)" }, fallback: boss())
    }

    /// Mr. Natas before the pod: his standing pose, the first of his walk frames.
    static func bossNatasIntro() -> SKTexture {
        animation(["boss_walk_natas_0"], fallback: boss()).first ?? boss()
    }

    /// Mr. Natas walking through his hall, ten frames.
    static func bossNatasWalkFrames() -> [SKTexture] {
        animation((0..<10).map { "boss_walk_natas_\($0)" }, fallback: boss())
    }

    /// Mr. Natas swinging his stick at the pod: eighteen frames.
    static func bossStickFrames() -> [SKTexture] {
        animation((0..<18).map { "boss_stick_\($0)" }, fallback: boss())
    }

    /// Mr. Natas's eye-laser: nine frames, five to fire and four to put away.
    static func bossLaserFrames() -> [SKTexture] {
        animation((0..<9).map { "boss_laser_\($0)" }, fallback: boss())
    }

    /// The eye-laser's beam sweeping round the hall: thirty-three frames.
    static func bossBeamFrames() -> [SKTexture] {
        animation((0..<33).map { "boss_beam_\($0)" }, fallback: glow())
    }

    /// The frame Mr. Natas falls on when the first stage is beaten.
    static func bossNatasDeath() -> SKTexture {
        animation(["boss_p1_death_0"], fallback: boss()).first ?? boss()
    }

    /// The guardian's true form appearing: the original's one frame.
    static func bossAppearing() -> SKTexture {
        animation(["boss_p2_intro_0"], fallback: boss()).first ?? boss()
    }

    /// The true form's body as its arm pushes out: four frames.
    static func bossArmBodyFrames() -> [SKTexture] {
        animation((0..<4).map { "boss_arm_body_\($0)" }, fallback: boss())
    }

    /// The true form's arm coming out of its shoulder: twenty frames.
    static func bossArmFrames() -> [SKTexture] {
        animation((0..<20).map { "boss_arm_\($0)" }, fallback: boss())
    }

    /// The true form spitting a fireball: sixteen frames, out and back.
    static func bossFireballFrames() -> [SKTexture] {
        animation((0..<16).map { "boss_fireball_\($0)" }, fallback: boss())
    }

    /// The true form's death, eleven frames.
    static func bossTrueFormDeathFrames() -> [SKTexture] {
        animation((0..<11).map { "boss_p2_death_\($0)" }, fallback: boss())
    }

    /// The Matter Transmitter's warp: the pod beamed up in forty-seven frames.
    /// The end of the warp runs the same frames back down.
    static func safeTeleportFrames() -> [SKTexture] {
        animation((0..<47).map { "teleport_safe_\($0)" }, fallback: pod())
    }

    /// The Quantum Teleporter's warp: forty-two frames, run back to arrive.
    static func riskyTeleportFrames() -> [SKTexture] {
        animation((0..<42).map { "teleport_risky_\($0)" }, fallback: pod())
    }

    /// A fireball the true form spits at the pod, glowing hot.
    static func fireball() -> SKTexture {
        texture("fireball", pixels: 8) { ctx, n in
            ctx.setFillColor(rgb(255, 120, 30, 0.9).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: n - 2, height: n - 2))
            ctx.setFillColor(rgb(255, 220, 120, 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: 2, y: 2, width: n - 4, height: n - 4))
        }
    }

    static func boss() -> SKTexture {
        texture("boss", pixels: 32) { ctx, n in
            fill(ctx, 0, 0, n, n, .clear)
            let carapace = rgb(74, 52, 92)
            let plate = rgb(112, 78, 138)
            let glow = rgb(255, 72, 92)
            let claw = rgb(200, 196, 210)

            fill(ctx, 8, 6, 16, 18, carapace)
            fill(ctx, 6, 9, 20, 12, carapace)
            fill(ctx, 10, 4, 12, 4, plate)
            fill(ctx, 10, 24, 12, 3, carapace)
            // eyes
            fill(ctx, 12, 12, 3, 3, glow)
            fill(ctx, 17, 12, 3, 3, glow)
            fill(ctx, 13, 13, 1, 1, .white)
            fill(ctx, 18, 13, 1, 1, .white)
            // mandibles
            fill(ctx, 8, 25, 3, 5, claw)
            fill(ctx, 21, 25, 3, 5, claw)
            // legs
            for (x, y) in [(3, 10), (3, 14), (25, 10), (25, 14)] {
                fill(ctx, x, y, 4, 2, plate)
            }
            fill(ctx, 4, 8, 3, 3, glow)
            fill(ctx, 25, 8, 3, 3, glow)
            // armour ridges
            for y in stride(from: 7, to: 24, by: 4) {
                fill(ctx, 9, y, 14, 1, plate)
            }
        }
    }

    // MARK: - Surface buildings

    /// The four surface shop buildings, drawn as whole pictures with their own
    /// signs, pumps, pipes and pads. The old original tile-grid art and the
    /// video-cut pictures are gone, so nothing older can show through.
    private static let surfacePictures: [BuildingKind: String] = [
        .fuelStation: "fuel_station",
        .mineralProcessor: "processor",
        .junkShop: "junk_shop",
        .upgradeShop: "upgrades_shop",
    ]

    /// Pixels of one tile in the newer video's frames: the pictures cut from
    /// them are drawn at the size the classic tiles are, so the buildings
    /// stand in the world beside the pod as the video's do.
    private static let pictureTilePixels: CGFloat = 52

    /// How far below the ground line the cut pictures reach, in tiles: their
    /// pads stand on the soil under the grass edge, so the picture's bottom
    /// sits this much lower than the tile top the early buildings stand on.
    private static let pictureSinkTiles: CGFloat = 0.2

    /// True when a building is drawn from one of the newer pictures, which
    /// already carry their own signs.
    static func hasSurfacePicture(_ kind: BuildingKind) -> Bool {
        guard let name = surfacePictures[kind] else { return false }
        return bundledImage(name) != nil
    }

    /// How far below the ground line a building's art reaches, in tiles.
    static func pictureSink(_ kind: BuildingKind) -> CGFloat {
        hasSurfacePicture(kind) ? pictureSinkTiles : 0
    }

    /// The bundled picture of a building: the drawn picture arrives on a
    /// bright green screen, which is keyed out and its art trimmed and sized
    /// to the world.
    private static func surfacePicture(_ name: String) -> UIImage? {
        let key = "surface|\(name)"
        if let cached = surfaceCache[key] { return cached }
        guard let image = bundledImage(name) else { return nil }
        let result: UIImage
        if let cg = image.cgImage, let keyed = chromaKeyedSurface(cg, name: name) {
            result = UIImage(cgImage: keyed, scale: image.scale,
                             orientation: image.imageOrientation)
        } else {
            result = image
        }
        surfaceCache[key] = result
        return result
    }

    /// The hovering save probe's drawn frames, keyed and scaled to the world,
    /// and how many frames sit side by side on its green-screen sheet.
    private static let probeFrameCount = 5
    private static let probePixelHeight: CGFloat = 241
    private static var saveProbeFrameCache: [SKTexture]?

    /// The save probe's frames: its sheet arrives on a bright green screen as
    /// five versions of the probe whose lower rotor turns through the loop.
    /// The screen is keyed out, every frame is trimmed to one shared box so
    /// the probe does not jitter, and the frames are scaled to the footprint
    /// the probe stands at in the world.
    static func saveProbeFrames() -> [SKTexture] {
        if let cached = saveProbeFrameCache { return cached }
        guard let image = bundledImage("save_probe_sheet")?.cgImage else { return [] }
        let frames = chromaKeyedProbeFrames(image)
        saveProbeFrameCache = frames
        return frames
    }

    private static func chromaKeyedProbeFrames(_ image: CGImage) -> [SKTexture] {
        let frameCount = probeFrameCount
        let width = image.width, height = image.height
        guard width >= frameCount, height > 0 else { return [] }
        let count = width * height * 4
        let work = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        work.initialize(repeating: 0, count: count)
        defer { work.deallocate() }
        guard let workCtx = CGContext(data: work, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return []
        }
        workCtx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        func corner(_ x: Int, _ y: Int) -> (CGFloat, CGFloat, CGFloat) {
            let i = (y * width + x) * 4
            return (CGFloat(work[i]) / 255, CGFloat(work[i + 1]) / 255, CGFloat(work[i + 2]) / 255)
        }
        let corners = [corner(2, 2), corner(width - 3, 2),
                       corner(2, height - 3), corner(width - 3, height - 3)]
        let kr = corners.reduce(0) { $0 + $1.0 } / 4
        let kg = corners.reduce(0) { $0 + $1.1 } / 4
        let kb = corners.reduce(0) { $0 + $1.2 } / 4
        let keyStrength = kg - max(kr, kb)
        guard kg > 0.7, kr < 0.35, kb < 0.35, keyStrength > 0.45 else { return [] }

        let lowExcess: CGFloat = 0.15
        let highExcess: CGFloat = 0.75
        let out = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        out.initialize(repeating: 0, count: count)
        defer { out.deallocate() }

        // Key the whole sheet and find the box every frame of the probe fills,
        // so one shared crop fits them all.
        var unionMinX = width, unionMaxX = -1, unionMinY = height, unionMaxY = -1
        for frame in 0..<frameCount {
            let cellStart = Int(CGFloat(frame) * CGFloat(width) / CGFloat(frameCount))
            let cellEnd = Int(CGFloat(frame + 1) * CGFloat(width) / CGFloat(frameCount))
            for y in 0..<height {
                for x in cellStart..<cellEnd {
                    let i = (y * width + x) * 4
                    let r = CGFloat(work[i]) / 255
                    let g = CGFloat(work[i + 1]) / 255
                    let b = CGFloat(work[i + 2]) / 255
                    let excess = max(0, (g - max(r, b)) / keyStrength)
                    if excess <= lowExcess {
                        out[i] = work[i]
                        out[i + 1] = UInt8(min(CGFloat(work[i + 1]), max(r, b) * 255))
                        out[i + 2] = work[i + 2]
                        out[i + 3] = 255
                    } else if excess < highExcess {
                        let cover = max(0.05, 1 - excess)
                        let inverse = 1 / cover
                        let ro = min(1, max(0, (r - (1 - cover) * kr) * inverse))
                        let bo = min(1, max(0, (b - (1 - cover) * kb) * inverse))
                        let go = min(max(ro, bo), max(0, (g - (1 - cover) * kg) * inverse))
                        let alpha = (highExcess - excess) / (highExcess - lowExcess)
                        out[i] = UInt8(max(0, min(255, ro * alpha * 255)))
                        out[i + 1] = UInt8(max(0, min(255, go * alpha * 255)))
                        out[i + 2] = UInt8(max(0, min(255, bo * alpha * 255)))
                        out[i + 3] = UInt8(max(0, min(255, alpha * 255)))
                    }
                    if out[i + 3] > 24 {
                        let across = x - cellStart
                        unionMinX = min(unionMinX, across)
                        unionMaxX = max(unionMaxX, across)
                        unionMinY = min(unionMinY, y)
                        unionMaxY = max(unionMaxY, y)
                    }
                }
            }
        }
        guard unionMaxX >= unionMinX, unionMaxY >= unionMinY,
              let keyedCtx = CGContext(data: out, width: width, height: height,
                                       bitsPerComponent: 8, bytesPerRow: width * 4,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let keyed = keyedCtx.makeImage() else { return [] }

        let cropWidth = unionMaxX - unionMinX + 1
        let cropHeight = unionMaxY - unionMinY + 1
        let finalHeight = Int(probePixelHeight)
        let finalWidth = max(1, Int((probePixelHeight * CGFloat(cropWidth)
                                     / CGFloat(cropHeight)).rounded()))
        let scaledCount = finalWidth * finalHeight * 4
        let scaled = UnsafeMutablePointer<UInt8>.allocate(capacity: scaledCount)
        scaled.initialize(repeating: 0, count: scaledCount)
        defer { scaled.deallocate() }

        var textures: [SKTexture] = []
        for frame in 0..<frameCount {
            let cellStart = Int(CGFloat(frame) * CGFloat(width) / CGFloat(frameCount))
            // The buffer's rows run upward, the image's downward.
            let crop = CGRect(x: cellStart + unionMinX,
                              y: height - 1 - unionMaxY,
                              width: cropWidth, height: cropHeight)
            guard let trimmed = keyed.cropping(to: crop),
                  let scaleCtx = CGContext(data: scaled, width: finalWidth, height: finalHeight,
                                           bitsPerComponent: 8, bytesPerRow: finalWidth * 4,
                                           space: CGColorSpaceCreateDeviceRGB(),
                                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                continue
            }
            scaleCtx.clear(CGRect(x: 0, y: 0, width: finalWidth, height: finalHeight))
            scaleCtx.interpolationQuality = .high
            scaleCtx.draw(trimmed, in: CGRect(x: 0, y: 0, width: finalWidth, height: finalHeight))
            guard let scaledImage = scaleCtx.makeImage() else { continue }
            let texture = SKTexture(cgImage: scaledImage)
            texture.filteringMode = .linear
            textures.append(texture)
        }
        return textures
    }

    /// The width each surface building's art stands at in the world, in the
    /// picture's own pixels at 52 pixels a tile: the newly drawn pictures come
    /// far larger on their green screen and are brought to this size.
    private static let surfacePictureWidths: [String: CGFloat] = [
        "fuel_station": 274,
        "processor": 372,
        "junk_shop": 360,
        "upgrades_shop": 368,
    ]

    /// Keys the bright green screen out of a newly drawn surface picture,
    /// trims it to the building itself and scales it to the width the
    /// building fills in the mine. Returns nil when the picture has no green
    /// screen to key, so older cuts are left as they are.
    private static func chromaKeyedSurface(_ image: CGImage, name: String) -> CGImage? {
        let targetWidth = surfacePictureWidths[name] ?? CGFloat(image.width)
        // Work at a little over the final size: the downscale before keying
        // softens the green edge so the matte stays smooth.
        let workWidth = max(8, Int(targetWidth * 1.6))
        let workHeight = max(8, Int(CGFloat(image.height) * CGFloat(workWidth)
                                    / CGFloat(image.width)))
        let pixelCount = workWidth * workHeight * 4
        let work = UnsafeMutablePointer<UInt8>.allocate(capacity: pixelCount)
        work.initialize(repeating: 0, count: pixelCount)
        defer { work.deallocate() }
        guard let workCtx = CGContext(data: work, width: workWidth, height: workHeight,
                                      bitsPerComponent: 8, bytesPerRow: workWidth * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        workCtx.interpolationQuality = .high
        workCtx.draw(image, in: CGRect(x: 0, y: 0, width: workWidth, height: workHeight))

        // The screen is the colour of the picture's corners.
        func corner(_ x: Int, _ y: Int) -> (CGFloat, CGFloat, CGFloat) {
            let i = (y * workWidth + x) * 4
            return (CGFloat(work[i]) / 255, CGFloat(work[i + 1]) / 255, CGFloat(work[i + 2]) / 255)
        }
        let corners = [corner(2, 2), corner(workWidth - 3, 2),
                       corner(2, workHeight - 3), corner(workWidth - 3, workHeight - 3)]
        let kr = corners.reduce(0) { $0 + $1.0 } / 4
        let kg = corners.reduce(0) { $0 + $1.1 } / 4
        let kb = corners.reduce(0) { $0 + $1.2 } / 4
        let keyStrength = kg - max(kr, kb)
        guard kg > 0.7, kr < 0.35, kb < 0.35, keyStrength > 0.45 else { return nil }

        // Key the screen out, recovering the colours blended into its edge,
        // and note the box the building itself fills.
        let lowExcess: CGFloat = 0.15
        let highExcess: CGFloat = 0.75
        let out = UnsafeMutablePointer<UInt8>.allocate(capacity: pixelCount)
        out.initialize(repeating: 0, count: pixelCount)
        defer { out.deallocate() }
        var minX = workWidth, maxX = -1, minY = workHeight, maxY = -1
        for y in 0..<workHeight {
            for x in 0..<workWidth {
                let i = (y * workWidth + x) * 4
                let r = CGFloat(work[i]) / 255
                let g = CGFloat(work[i + 1]) / 255
                let b = CGFloat(work[i + 2]) / 255
                let excess = max(0, (g - max(r, b)) / keyStrength)
                if excess <= lowExcess {
                    // The building itself: ease any green cast off its pixels.
                    out[i] = work[i]
                    out[i + 1] = UInt8(min(CGFloat(work[i + 1]), max(r, b) * 255))
                    out[i + 2] = work[i + 2]
                    out[i + 3] = 255
                } else if excess < highExcess {
                    // The green edge: recover the colour blended into the
                    // screen and fade it in with the screen's own coverage.
                    let cover = max(0.05, 1 - excess)
                    let inverse = 1 / cover
                    let ro = min(1, max(0, (r - (1 - cover) * kr) * inverse))
                    let bo = min(1, max(0, (b - (1 - cover) * kb) * inverse))
                    let go = min(max(ro, bo), max(0, (g - (1 - cover) * kg) * inverse))
                    let alpha = (highExcess - excess) / (highExcess - lowExcess)
                    out[i] = UInt8(max(0, min(255, ro * alpha * 255)))
                    out[i + 1] = UInt8(max(0, min(255, go * alpha * 255)))
                    out[i + 2] = UInt8(max(0, min(255, bo * alpha * 255)))
                    out[i + 3] = UInt8(max(0, min(255, alpha * 255)))
                }
                if out[i + 3] > 24 {
                    minX = min(minX, x)
                    maxX = max(maxX, x)
                    minY = min(minY, y)
                    maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX, maxY >= minY,
              let keyedCtx = CGContext(data: out, width: workWidth, height: workHeight,
                                       bitsPerComponent: 8, bytesPerRow: workWidth * 4,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let keyed = keyedCtx.makeImage() else { return nil }
        // The buffer's rows run upward, the image's downward.
        let cropRect = CGRect(x: minX, y: workHeight - 1 - maxY,
                              width: maxX - minX + 1, height: maxY - minY + 1)
        guard let trimmed = keyed.cropping(to: cropRect) else { return nil }

        let finalWidth = max(1, Int(targetWidth))
        let finalHeight = max(1, Int(CGFloat(trimmed.height) * targetWidth
                                     / CGFloat(trimmed.width)))
        let scaleCount = finalWidth * finalHeight * 4
        let scaled = UnsafeMutablePointer<UInt8>.allocate(capacity: scaleCount)
        scaled.initialize(repeating: 0, count: scaleCount)
        defer { scaled.deallocate() }
        guard let scaleCtx = CGContext(data: scaled, width: finalWidth, height: finalHeight,
                                       bitsPerComponent: 8, bytesPerRow: finalWidth * 4,
                                       space: CGColorSpaceCreateDeviceRGB(),
                                       bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }
        scaleCtx.interpolationQuality = .high
        scaleCtx.draw(trimmed, in: CGRect(x: 0, y: 0, width: finalWidth, height: finalHeight))
        return scaleCtx.makeImage()
    }

    /// Footprint of a building in tiles: the bundled picture's own size, or a
    /// plain two-tile box for the drawn fallback when no picture is present.
    static func buildingTiles(_ kind: BuildingKind) -> CGSize {
        if let name = surfacePictures[kind], let image = surfacePicture(name) {
            let width = image.size.width * image.scale
            let height = image.size.height * image.scale
            return CGSize(width: width / pictureTilePixels,
                          height: height / pictureTilePixels)
        }
        return CGSize(width: 2, height: 2)
    }

    static func building(_ kind: BuildingKind) -> SKTexture {
        let name = "building_\(kind.rawValue)"
        if let cached = cache[name] { return cached }

        let texture: SKTexture
        var filtering: SKTextureFilteringMode = .nearest
        if let picture = surfacePictures[kind], let image = surfacePicture(picture) {
            texture = SKTexture(image: image)
            // The drawn pictures are smooth renders, so they read best with
            // linear filtering rather than nearest-neighbour steps.
            filtering = .linear
        } else {
            texture = render(pixels: 32) { ctx, n in drawBuilding(ctx, n, kind) }
        }
        texture.filteringMode = filtering
        cache[name] = texture
        return texture
    }

    private static func drawBuilding(_ ctx: CGContext, _ n: Int, _ kind: BuildingKind) {
        fill(ctx, 0, 0, n, n, .clear)
        let wall = rgb(206, 200, 188)
        let roof = kind.tint.uiRGBA
        let dark = rgb(96, 92, 88)

        switch kind {
        case .fuelStation:
            fill(ctx, 4, 12, 24, 14, wall)
            fill(ctx, 2, 8, 28, 5, roof)
            fill(ctx, 8, 16, 6, 6, rgb(70, 78, 92))
            fill(ctx, 18, 16, 6, 6, rgb(70, 78, 92))
            fill(ctx, 6, 26, 4, 6, dark)
            fill(ctx, 22, 26, 4, 6, dark)
            fill(ctx, 14, 2, 4, 8, roof)
            fill(ctx, 12, 0, 8, 3, roof)
        case .mineralProcessor:
            fill(ctx, 3, 10, 26, 16, wall)
            fill(ctx, 1, 6, 30, 5, roof)
            fill(ctx, 8, 14, 16, 8, rgb(70, 78, 92))
            fill(ctx, 10, 16, 12, 1, rgb(160, 220, 255))
            fill(ctx, 10, 19, 12, 1, rgb(160, 220, 255))
            fill(ctx, 6, 26, 5, 6, dark)
            fill(ctx, 21, 26, 5, 6, dark)
        case .junkShop:
            fill(ctx, 4, 13, 24, 13, wall)
            fill(ctx, 2, 9, 28, 5, roof)
            fill(ctx, 9, 17, 14, 6, rgb(70, 78, 92))
            fill(ctx, 6, 26, 4, 6, dark)
            fill(ctx, 22, 26, 4, 6, dark)
            fill(ctx, 24, 4, 6, 6, rgb(180, 90, 60))
            fill(ctx, 25, 2, 4, 3, rgb(200, 200, 200))
        case .upgradeShop:
            fill(ctx, 6, 9, 20, 17, wall)
            fill(ctx, 4, 5, 24, 5, roof)
            fill(ctx, 13, 0, 6, 6, roof)
            fill(ctx, 11, 16, 10, 7, rgb(70, 78, 92))
            fill(ctx, 15, 17, 2, 5, rgb(230, 240, 250))
            fill(ctx, 9, 26, 4, 6, dark)
            fill(ctx, 19, 26, 4, 6, dark)
        }
        // ground shadow line
        fill(ctx, 0, 30, n, 2, rgb(52, 40, 32, 0.55))
    }

    // MARK: - Surface dressing

    /// The sky above the surface, deep blue up top fading to a pale horizon at
    /// the grass row, drawn as a column of bands and stretched over the sky.
    static func sky() -> SKTexture {
        if let cached = cache["sky"] { return cached }
        let rows = 64
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1, height: CGFloat(rows)), format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            for row in 0..<rows {
                let t = CGFloat(row) / CGFloat(rows - 1)
                let red = (22 + (104 - 22) * t) / 255
                let green = (62 + (176 - 62) * t) / 255
                let blue = (140 + (224 - 140) * t) / 255
                cg.setFillColor(UIColor(red: red, green: green, blue: blue, alpha: 1).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(row), width: 1, height: 1))
            }
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["sky"] = texture
        return texture
    }

    /// The warm band along the horizon at dawn and dusk: orange at its foot
    /// rising into pink and fading out into the sky above, drawn as a column
    /// of bands and stretched over the horizon.
    static func horizonWarmth() -> SKTexture {
        if let cached = cache["horizonWarmth"] { return cached }
        let rows = 48
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1, height: CGFloat(rows)),
                                              format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.clear(CGRect(x: 0, y: 0, width: 1, height: CGFloat(rows)))
            for row in 0..<rows {
                // Row 0 is the top of the band and the last row sits on the
                // horizon, where the orange is strongest.
                let t = CGFloat(row) / CGFloat(rows - 1)
                let alpha = pow(t, 1.8) * 0.62
                let green = (112 + (152 - 112) * Double(t)) / 255
                let blue = (158 + (70 - 158) * Double(t)) / 255
                cg.setFillColor(UIColor(red: 1, green: CGFloat(green), blue: CGFloat(blue),
                                        alpha: alpha).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(row), width: 1, height: 1))
            }
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["horizonWarmth"] = texture
        return texture
    }

    /// The sun that arcs over the mine by day, disc and rays as in the original.
    static func sun() -> SKTexture {
        texture("sun", pixels: 64) { ctx, n in
            let c = CGFloat(n)
            let centre = c / 2
            let ray = rgb(255, 206, 78, 0.85)
            for i in 0..<12 {
                let angle = CGFloat(i) * (2 * CGFloat.pi / 12)
                ctx.saveGState()
                ctx.translateBy(x: centre, y: centre)
                ctx.rotate(by: angle)
                fill(ctx, -Int(c * 0.04), -Int(c * 0.5), Int(c * 0.08), Int(c * 0.2), ray)
                ctx.restoreGState()
            }
            let rim = rgb(255, 160, 36)
            let disc = rgb(255, 228, 96)
            ctx.setFillColor(rim.cgColor)
            ctx.fillEllipse(in: CGRect(x: c * 0.22, y: c * 0.22, width: c * 0.56, height: c * 0.56))
            ctx.setFillColor(disc.cgColor)
            ctx.fillEllipse(in: CGRect(x: c * 0.27, y: c * 0.27, width: c * 0.46, height: c * 0.46))
        }
    }

    /// The crescent moon that takes the sun's place through the night.
    static func moon() -> SKTexture {
        texture("moon", pixels: 32) { ctx, n in
            let c = CGFloat(n)
            ctx.setFillColor(rgb(226, 232, 246).cgColor)
            ctx.fillEllipse(in: CGRect(x: c * 0.2, y: c * 0.2, width: c * 0.6, height: c * 0.6))
            ctx.setBlendMode(.clear)
            ctx.fillEllipse(in: CGRect(x: c * 0.36, y: c * 0.12, width: c * 0.58, height: c * 0.58))
            ctx.setBlendMode(.normal)
        }
    }

    /// A small star for the night sky: a pixelled four-point sparkle that
    /// reads as a bright point when it is drawn small.
    static func star() -> SKTexture {
        texture("star", pixels: 5) { ctx, n in
            fill(ctx, 0, 0, n, n, .clear)
            fill(ctx, 2, 0, 1, 5, .white)
            fill(ctx, 0, 2, 5, 1, .white)
            fill(ctx, 1, 1, 3, 3, .white)
        }
    }

    /// The top row of the mine: a grey concrete sidewalk laid as rectangular
    /// slabs over brown soil across the whole surface, matching the pads the
    /// shop buildings stand on. Drawn here with the newer smooth look, so no
    /// pictures of the old town show behind the shop buildings, and no grass
    /// breaks the sidewalk up.
    static func surfaceGround(_ variant: Int, underBuilding: Bool) -> SKTexture {
        let step = variant % 3
        let key = "surfaceGround|sidewalk|\(step)"
        if let cached = cache[key] { return cached }
        let side = 64
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let n = CGFloat(side)
            let top: CGFloat = 18
            // The soil the sidewalk sits on: brown with soft clods and pebbles.
            cg.setFillColor(UIColor(red: 0.34, green: 0.24, blue: 0.17, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: n, height: n))
            var seed = UInt64(0xC0D3_5701) &+ UInt64(step) &* 0x9E37_79B9
            for _ in 0..<130 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let fx = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let fy = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let pick = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
                let size = 2 + 5 * pick
                let tone: CGFloat = pick > 0.55 ? 1 : -1
                cg.setFillColor(UIColor(red: 0.34 + tone * 0.055, green: 0.24 + tone * 0.045,
                                        blue: 0.17 + tone * 0.03, alpha: 0.6).cgColor)
                cg.fillEllipse(in: CGRect(x: fx * n - size / 2,
                                          y: top + 2 + fy * (n - top - 4) - size / 2,
                                          width: size, height: size * 0.7))
            }
            // The shade right under the sidewalk's edge.
            cg.setFillColor(UIColor(red: 0, green: 0, blue: 0, alpha: 0.2).cgColor)
            cg.fill(CGRect(x: 0, y: top, width: n, height: 3))
            // The concrete sidewalk slab: a light grey rectangle with its lit
            // top edge, a dark seam along its foot and a joint between slabs.
            cg.setFillColor(UIColor(red: 0.64, green: 0.62, blue: 0.59, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: n, height: top))
            cg.setFillColor(UIColor(red: 0.74, green: 0.72, blue: 0.69, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: n, height: 2))
            cg.setFillColor(UIColor(red: 0.46, green: 0.44, blue: 0.42, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: top - 2, width: n, height: 2))
            cg.setFillColor(UIColor(red: 0.53, green: 0.51, blue: 0.49, alpha: 0.7).cgColor)
            cg.fill(CGRect(x: n / 2, y: 2, width: 1, height: top - 4))
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache[key] = texture
        return texture
    }

    /// The mother ship at the surface, when the original art is bundled.
    static func mothership() -> SKTexture? {
        guard let image = bundledImage("mothership") else { return nil }
        let texture = SKTexture(image: image)
        texture.filteringMode = .nearest
        return texture
    }

    /// The original's dust puff that lifts out of the hole as the drill cuts.
    static func smoke() -> SKTexture {
        texture("smoke", pixels: 8) { ctx, n in
            ctx.setFillColor(rgb(214, 206, 196, 0.75).cgColor)
            ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: n - 2, height: n - 2))
            ctx.setFillColor(rgb(160, 150, 138, 0.5).cgColor)
            ctx.fillEllipse(in: CGRect(x: 2, y: 2, width: n - 4, height: n - 4))
        }
    }

    /// A little chip of dirt the drill throws out.
    static func chunk() -> SKTexture {
        texture("chunk", pixels: 4) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(120, 90, 62))
            fill(ctx, 0, 0, n, 1, rgb(160, 124, 88))
        }
    }

    /// The original's dirt chips: a sheet of 2 columns and 4 rows of 15×15
    /// chips, which the loader slices. Falls back to the one drawn chip.
    static func chunkFrames() -> [SKTexture] {
        let key = "chunkFrames"
        if let cached = framesCache[key] { return cached }

        var frames: [SKTexture] = []
        if let image = bundledImage("chunk"), let cg = image.cgImage {
            let sheet = SKTexture(cgImage: cg)
            sheet.filteringMode = .nearest
            let cols = 2
            let rows = 4
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(x: CGFloat(col) / CGFloat(cols),
                                      y: CGFloat(row) / CGFloat(rows),
                                      width: 1 / CGFloat(cols),
                                      height: 1 / CGFloat(rows))
                    let frame = SKTexture(rect: rect, in: sheet)
                    frame.filteringMode = .nearest
                    frames.append(frame)
                }
            }
        }
        if frames.isEmpty { frames = [chunk()] }
        framesCache[key] = frames
        return frames
    }

    static func particle() -> SKTexture {
        texture("particle", pixels: 4) { ctx, n in
            fill(ctx, 0, 0, n, n, .white)
        }
    }

    static func glow() -> SKTexture {
        texture("glow", pixels: 16) { ctx, n in
            for r in stride(from: n / 2, through: 1, by: -1) {
                let alpha = 1.0 - Double(r) / Double(n / 2)
                ctx.setFillColor(UIColor(white: 1, alpha: alpha * 0.5).cgColor)
                ctx.fillEllipse(in: CGRect(x: n / 2 - r, y: n / 2 - r, width: r * 2, height: r * 2))
            }
        }
    }

    /// A faint wisp of rising heat over a lava pocket: a small pale wavy
    /// streak that drifts up and fades, drawn once and reused.
    static func heatShimmer() -> SKTexture {
        texture("heatShimmer", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, .clear)
            let upper = rgb(255, 196, 130, 0.6)
            let lower = rgb(255, 168, 92, 0.45)
            for y in 0..<n {
                let phase = Double(y) / Double(n) * 2 * Double.pi
                let x = 8 + Int((sin(phase) * 4).rounded())
                fill(ctx, max(0, x - 1), y, 2, 1, y > n / 2 ? upper : lower)
            }
        }
    }

    /// The pod's lamp glow deep in the mine: a soft round pool of warm light,
    /// bright at its centre and fading smoothly into nothing at its edge.
    static func lampGlow() -> SKTexture {
        if let cached = cache["lampGlow"] { return cached }
        let side = 64
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let colours = [
                UIColor(red: 1, green: 0.93, blue: 0.74, alpha: 1).cgColor,
                UIColor(red: 1, green: 0.89, blue: 0.64, alpha: 0.55).cgColor,
                UIColor(red: 1, green: 0.86, blue: 0.58, alpha: 0).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.45, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colours, locations: locations) else { return }
            let centre = CGPoint(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
            cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                  endCenter: centre, endRadius: CGFloat(side) / 2,
                                  options: [])
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["lampGlow"] = texture
        return texture
    }

    /// The soft dark oval shadow the pod casts on the rock or ground beneath
    /// it: darkest in the middle and feathering out to nothing at its rim.
    static func podShadow() -> SKTexture {
        if let cached = cache["podShadow"] { return cached }
        let side = 64
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let colours = [
                UIColor(white: 0, alpha: 0.9).cgColor,
                UIColor(white: 0, alpha: 0.55).cgColor,
                UIColor(white: 0, alpha: 0).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.45, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colours, locations: locations) else { return }
            let centre = CGPoint(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
            cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                  endCenter: centre, endRadius: CGFloat(side) / 2,
                                  options: [])
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["podShadow"] = texture
        return texture
    }

    /// The soft red rim of light around the screen as the pod's hull is hit:
    /// clear across the middle and deepening toward the corners, so the pod
    /// and the rock around it stay readable.
    static func hitRim() -> SKTexture {
        if let cached = cache["hitRim"] { return cached }
        let side = 128
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let colours = [
                UIColor(red: 0.92, green: 0.1, blue: 0.1, alpha: 0).cgColor,
                UIColor(red: 0.92, green: 0.1, blue: 0.1, alpha: 0.16).cgColor,
                UIColor(red: 0.92, green: 0.1, blue: 0.1, alpha: 1).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.55, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colours, locations: locations) else { return }
            let centre = CGPoint(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
            // The node is drawn twice the screen's size to cover the camera's
            // shake, so the visible screen reaches a little over a third of
            // the way out from the middle of the texture.
            cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                  endCenter: centre, endRadius: CGFloat(side) * 0.35,
                                  options: [.drawsAfterEndLocation])
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["hitRim"] = texture
        return texture
    }

    /// The soft dark vignette over the screen deep in the mine: clear across
    /// the middle and deepening smoothly toward the corners, so the far rock
    /// reads as darker and closer.
    static func vignette() -> SKTexture {
        if let cached = cache["vignette"] { return cached }
        let side = 128
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let colours = [
                UIColor(red: 0.01, green: 0.015, blue: 0.03, alpha: 0).cgColor,
                UIColor(red: 0.01, green: 0.015, blue: 0.03, alpha: 0.22).cgColor,
                UIColor(red: 0.01, green: 0.015, blue: 0.03, alpha: 1).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.55, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colours, locations: locations) else { return }
            let centre = CGPoint(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
            // The node is drawn twice the screen's size to cover the camera's
            // shake, so the visible screen reaches a little over a third of
            // the way out from the middle of the texture.
            cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                  endCenter: centre, endRadius: CGFloat(side) * 0.35,
                                  options: [.drawsAfterEndLocation])
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["vignette"] = texture
        return texture
    }

    /// The warm orange-red glow around a lava pocket: a soft round light,
    /// warmest at its centre and fading smoothly out into the rock around it.
    static func lavaGlow() -> SKTexture {
        if let cached = cache["lavaGlow"] { return cached }
        let side = 64
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                               format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let colours = [
                UIColor(red: 1, green: 0.52, blue: 0.2, alpha: 0.85).cgColor,
                UIColor(red: 1, green: 0.3, blue: 0.1, alpha: 0.36).cgColor,
                UIColor(red: 1, green: 0.2, blue: 0.05, alpha: 0).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0, 0.45, 1]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colours, locations: locations) else { return }
            let centre = CGPoint(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
            cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                  endCenter: centre, endRadius: CGFloat(side) / 2,
                                  options: [])
        }
        let texture = SKTexture(image: image)
        texture.filteringMode = .linear
        cache["lavaGlow"] = texture
        return texture
    }
}

// MARK: - Colour helpers

extension UIColor {
    /// The colour as an opaque `UIColor` for tile tinting.
    var uiRGBA: UIColor { self }

    func lighter(by amount: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        return UIColor(red: min(1, r + amount), green: min(1, g + amount),
                       blue: min(1, b + amount), alpha: a)
    }

    func darker(by amount: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        return UIColor(red: max(0, r - amount), green: max(0, g - amount),
                       blue: max(0, b - amount), alpha: a)
    }
}
