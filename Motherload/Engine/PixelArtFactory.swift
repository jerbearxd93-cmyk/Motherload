//
//  PixelArtFactory.swift
//  Motherload
//
//  Every sprite is drawn procedurally into a tiny bitmap and scaled up with
//  nearest-neighbour filtering, which gives crisp pixel art with no assets.
//  If a PNG with the same name is shipped in the bundle it is used instead.
//

import Foundation
import SpriteKit
import UIKit

enum PixelArtFactory {

    private static var cache: [String: SKTexture] = [:]
    private static var framesCache: [String: [SKTexture]] = [:]

    // MARK: - Bundle assets

    /// Looks for a shipped PNG under the name the sprite is known by:
    /// `Sprites/pod.png`, `Art/pod.png`, or `pod.png` anywhere in the bundle.
    /// Returns nil when the build has no such asset, so the procedural art runs.
    static func bundledImage(_ name: String) -> UIImage? {
        for candidate in ["Sprites/\(name)", "Art/\(name)", name] {
            if let image = UIImage(named: candidate) {
                return image
            }
        }
        // Fall back to a flat search, covering asset-catalog and subfolder layouts.
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let data = try? Data(contentsOf: url) {
            return UIImage(data: data)
        }
        return nil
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

    static func dirt(_ variant: Int) -> SKTexture {
        texture("dirt_\(variant)", pixels: 16) { ctx, n in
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

    static func hardRock(_ variant: Int) -> SKTexture {
        texture("hardrock_\(variant)", pixels: 16) { ctx, n in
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
        texture("boulder_\(variant)", pixels: 16) { ctx, n in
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

    static func lava() -> SKTexture {
        texture("lava", pixels: 16) { ctx, n in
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

    static func pod() -> SKTexture {
        texture("pod", pixels: 24) { ctx, n in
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

    static func boss() -> SKTexture {        texture("boss", pixels: 32) { ctx, n in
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

    static func building(_ kind: BuildingKind) -> SKTexture {
        texture("building_\(kind.rawValue)", pixels: 32) { ctx, n in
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
    }

    // MARK: - Surface dressing

    static func surfaceSky() -> SKTexture {
        texture("sky", pixels: 8) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(28, 22, 40))
            fill(ctx, 0, 0, n, 2, rgb(52, 38, 66))
        }
    }

    static func surfaceGround() -> SKTexture {
        texture("surface_ground", pixels: 16) { ctx, n in
            fill(ctx, 0, 0, n, n, rgb(158, 96, 62))
            for i in 0..<20 {
                let x = Int(hash(i, 21, 61) * Double(n))
                let y = Int(hash(i, 23, 67) * Double(n))
                fill(ctx, x, y, 2, 1, rgb(186, 120, 78, 0.7))
            }
            fill(ctx, 0, 0, n, 1, rgb(206, 138, 92))
        }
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
