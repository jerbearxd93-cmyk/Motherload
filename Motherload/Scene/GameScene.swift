//
//  GameScene.swift
//  Motherload
//
//  The SpriteKit world: tile rendering, pod physics, drilling, explosions,
//  the surface buildings and the final boss.
//

import SpriteKit
import UIKit

final class GameScene: SKScene {

    private let model: GameViewModel
    private var world: MineWorld

    private let cameraNode = SKCameraNode()
    private let worldNode = SKNode()
    private let podNode = SKSpriteNode()
    private let flameNode = SKSpriteNode()
    private var tileNodes: [Int: SKSpriteNode] = [:]
    private var boss: SKSpriteNode?
    private let skyNode = SKSpriteNode()
    private let backdropNode = SKSpriteNode()
    private let sunNode = SKSpriteNode()
    private let moonNode = SKSpriteNode()
    private let nightShade = SKSpriteNode()
    private var dayTime: Double = 0

    private let tile = World.tile
    private var velocity = CGVector.zero
    private var grounded = false
    private var drillTarget: Int?
    private var drillProgress: Double = 0
    /// Where the pod was along its drilling axis when it started cutting the
    /// current tile, and the way it is cutting, so it can work its way through.
    private var drillStart: CGPoint = .zero
    private var drillDir = CGVector(dx: 0, dy: -1)
    /// How long the drill has been cutting the current tile, for its rocking.
    private var digTime: Double = 0
    private var digDustTimer: Double = 0
    private var drillingLoop = false
    private var thrustingLoop = false
    private var lowFuelTimer: Double = 0
    private var telemetryTimer: Double = 0
    private var autosaveDirty = false
    private var lastTime: TimeInterval = 0

    private var bossHP: Double = Boss.health
    private var bossTime: Double = 0
    private var bossStrikeCooldown: Double = 0
    private var bossRamCooldown: Double = 0

    /// The mother ship and the spot it parks at above the mine.
    private var shipNode: SKSpriteNode?
    private var shipPark = CGPoint.zero
    /// The original's intro after New Game: the ship brings the pod in, drops
    /// it at the surface and leaves the screen. Its own clock runs until then.
    private var introRunning = false
    private var introTime: Double = 0
    private var introPodX: CGFloat = 0

    init(model: GameViewModel, size: CGSize) {
        self.model = model
        let seed = model.save.worldSeed == 0 ? MineWorld.newSeed() : model.save.worldSeed
        self.world = MineWorld(seed: seed, mined: model.save.minedTiles)
        super.init(size: size)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("GameScene is created in code only")
    }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        guard worldNode.parent == nil else { return }
        backgroundColor = UIColor(red: 0.09, green: 0.07, blue: 0.14, alpha: 1)
        addChild(worldNode)
        addChild(cameraNode)
        camera = cameraNode
        buildBackdrop()
        buildSurface()
        buildSky()
        buildPod()
        placePodAtSurface()

        if model.save.worldSeed != world.seed {
            let seed = world.seed
            let mined = world.minedList
            DispatchQueue.main.async { [weak self] in
                self?.model.storeWorld(seed: seed, mined: mined)
            }
        }
    }

    private func buildBackdrop() {
        backdropNode.color = UIColor(red: 0.17, green: 0.12, blue: 0.10, alpha: 1)
        backdropNode.size = CGSize(width: World.widthPoints + 800,
                                   height: World.heightPoints + 800)
        backdropNode.anchorPoint = CGPoint(x: 0, y: 1)
        backdropNode.position = CGPoint(x: -400, y: 0)
        backdropNode.zPosition = -20
        worldNode.addChild(backdropNode)
    }

    /// The cave behind the tunnels takes the original's colours with depth:
    /// earthy brown by the surface, then blue-black down in the mine.
    private func backdropColor(forDepth depth: Double) -> UIColor {
        let stops: [(depth: Double, red: Double, green: Double, blue: Double)] = [
            (0, 0.62, 0.48, 0.36),
            (3_000, 0.58, 0.44, 0.33),
            (6_000, 0.52, 0.38, 0.28),
            (9_500, 0.44, 0.30, 0.22),
        ]
        if depth <= stops[0].depth {
            return UIColor(red: CGFloat(stops[0].red), green: CGFloat(stops[0].green),
                           blue: CGFloat(stops[0].blue), alpha: 1)
        }
        for index in 1..<stops.count {
            let low = stops[index - 1]
            let high = stops[index]
            if depth <= high.depth {
                let t = (depth - low.depth) / (high.depth - low.depth)
                return UIColor(red: CGFloat(low.red + (high.red - low.red) * t),
                               green: CGFloat(low.green + (high.green - low.green) * t),
                               blue: CGFloat(low.blue + (high.blue - low.blue) * t),
                               alpha: 1)
            }
        }
        let last = stops[stops.count - 1]
        return UIColor(red: CGFloat(last.red), green: CGFloat(last.green),
                       blue: CGFloat(last.blue), alpha: 1)
    }

    private func buildSurface() {
        buildMothership()
        let ground = World.yTop(forRow: World.surfaceRow)
        for kind in BuildingKind.allCases {
            let footprint = PixelArtFactory.buildingTiles(kind)
            let size = CGSize(width: footprint.width * tile, height: footprint.height * tile)
            let building = SKSpriteNode(texture: PixelArtFactory.building(kind), size: size)
            building.anchorPoint = CGPoint(x: 0.5, y: 0)
            building.position = CGPoint(x: (kind.column + 0.5) * tile, y: ground)
            building.zPosition = 5

            let label = SKLabelNode(fontNamed: "Menlo-Bold")
            label.text = kind.displayName.uppercased()
            label.fontSize = 9
            label.fontColor = kind.tint
            label.verticalAlignmentMode = .bottom
            label.position = CGPoint(x: 0, y: size.height + 4)
            building.addChild(label)

            worldNode.addChild(building)
        }
    }

    /// The mother ship the pod launches from, when its art is bundled.
    private func buildMothership() {
        guard let texture = PixelArtFactory.mothership() else { return }
        // The art is 300x88 pixels at 50 pixels a tile: six tiles wide.
        let width = tile * 6
        let ship = SKSpriteNode(texture: texture,
                                size: CGSize(width: width, height: width * 88 / 300))
        ship.anchorPoint = CGPoint(x: 0.5, y: 1)
        shipPark = CGPoint(x: World.widthPoints / 2, y: 0)
        ship.position = shipPark
        ship.zPosition = -5
        worldNode.addChild(ship)
        shipNode = ship
    }

    private func buildPod() {
        podNode.texture = PixelArtFactory.pod()
        podNode.size = CGSize(width: 42, height: 42)
        podNode.zPosition = 20
        worldNode.addChild(podNode)

        flameNode.texture = PixelArtFactory.glow()
        flameNode.size = CGSize(width: 20, height: 20)
        flameNode.color = UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1)
        flameNode.colorBlendFactor = 1
        flameNode.position = CGPoint(x: 0, y: -21)
        flameNode.zPosition = -1
        flameNode.isHidden = true

        // A bundled thruster.png strip animates; without one the procedural glow stands in.
        let frames = PixelArtFactory.animation("thruster",
                                               frames: 3,
                                               fallback: PixelArtFactory.glow())
        if frames.count > 1 {
            flameNode.colorBlendFactor = 0
            flameNode.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                                    timePerFrame: 0.08,
                                                                    resize: false,
                                                                    restore: true)))
        }
        // The original pod frames already draw the thruster flame, so the
        // procedural glow only stands in when those frames are missing.
        podArtHasFlame = PixelArtFactory.podFrames().count > 1
        if podArtHasFlame {
            flameNode.isHidden = true
        }
        podNode.addChild(flameNode)
        setPodAnimation(.flying)
    }

    /// Which animation the pod sprite plays: flying with its rotor spinning,
    /// cutting down through the ground, or the original's blade and drill
    /// transitions as it rests at the surface and starts to dig.
    private enum PodAnimation: Equatable {
        case flying, drilling, opening, ground, drillOut
    }

    private var podAnimation: PodAnimation?
    /// True when the bundled pod frames already draw the thruster flame.
    private var podArtHasFlame = false
    private var podBreaking = false
    /// The angle the pod sprite has turned to, in radians.
    private var podFacing: CGFloat = 0

    private func setPodAnimation(_ wanted: PodAnimation) {
        guard wanted != podAnimation else { return }
        podAnimation = wanted
        podNode.removeAction(forKey: "pod")
        switch wanted {
        case .flying:
            loopPod(PixelArtFactory.podFrames(), time: 0.09)
        case .drilling:
            loopPod(PixelArtFactory.drillFrames(), time: 0.06)
        case .ground:
            loopPod(PixelArtFactory.groundFrames(), time: 0.11)
        case .opening:
            // The blades open out as the pod comes to rest at the surface.
            podNode.run(SKAction.sequence([
                SKAction.animate(with: PixelArtFactory.openFrames(),
                                 timePerFrame: 0.045, resize: false, restore: false),
                SKAction.repeatForever(SKAction.animate(with: PixelArtFactory.groundFrames(),
                                                         timePerFrame: 0.11,
                                                         resize: false,
                                                         restore: true)),
            ]), withKey: "pod")
        case .drillOut:
            // The drill comes out before the pod cuts down through the ground.
            podNode.run(SKAction.sequence([
                SKAction.animate(with: PixelArtFactory.drillOutFrames(),
                                 timePerFrame: 0.05, resize: false, restore: false),
                SKAction.repeatForever(SKAction.animate(with: PixelArtFactory.drillFrames(),
                                                         timePerFrame: 0.06,
                                                         resize: false,
                                                         restore: true)),
            ]), withKey: "pod")
        }
    }

    private func loopPod(_ frames: [SKTexture], time: TimeInterval) {
        podNode.texture = frames[0]
        guard frames.count > 1 else { return }
        podNode.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                            timePerFrame: time,
                                                            resize: false,
                                                            restore: true)),
                    withKey: "pod")
    }

    /// Where the pod starts, in the air above the surface grass row.
    private var surfaceSpawn: CGPoint {
        CGPoint(x: CGFloat(18) * tile + tile / 2,
                y: World.yTop(forRow: World.surfaceRow) + tile * 2)
    }

    private var isAtSurface: Bool {
        podNode.position.y > World.yTop(forRow: World.surfaceRow)
    }

    private var chamberTop: CGFloat { -CGFloat(Boss.chamberRow) * tile }
    private var chamberBottom: CGFloat { -CGFloat(Boss.chamberRow + Boss.chamberHeightRows) * tile }

    private func placePodAtSurface() {
        clearDrillTarget()
        podNode.position = surfaceSpawn
        velocity = .zero
        grounded = false
        cameraNode.position = podNode.position
        autosaveDirty = true
    }

    private func rebuildWorld() {
        for node in tileNodes.values {
            node.removeFromParent()
        }
        tileNodes.removeAll()
        boss?.removeFromParent()
        boss = nil
        world = MineWorld(seed: MineWorld.newSeed(), mined: [])
        bossHP = Boss.health
        model.clearBoss()
        model.storeWorld(seed: world.seed, mined: [])
        placePodAtSurface()
        autosaveDirty = false
    }

    // MARK: - Frame loop

    override func update(_ currentTime: TimeInterval) {
        let elapsed = lastTime == 0 ? 0 : currentTime - lastTime
        lastTime = currentTime
        let dt = min(elapsed, 1.0 / 30.0)

        processCommands()
        updateIntro(dt)

        let running = model.hasStarted && !model.showingMenu && !model.isModalPresented
            && !introRunning
        if running {
            stepPhysics(dt)
            updateBoss(dt)
            updateTelemetry(dt)
        } else {
            model.input.direction = .zero
            stopLoops()
        }

        refreshTiles()
        updateCamera(dt)
        updateSky(dt)
        updatePodBreak()
    }

    // MARK: - Sky

    /// The sky over the surface and the sun and moon that cross it.
    private func buildSky() {
        let horizon = World.yTop(forRow: World.surfaceRow)
        let skyHeight = World.heightPoints + 600
        skyNode.texture = PixelArtFactory.sky()
        skyNode.size = CGSize(width: World.widthPoints + 800, height: skyHeight)
        skyNode.anchorPoint = CGPoint(x: 0, y: 1)
        skyNode.position = CGPoint(x: -400, y: horizon + skyHeight)
        skyNode.zPosition = -19
        worldNode.addChild(skyNode)

        sunNode.texture = PixelArtFactory.sun()
        sunNode.size = CGSize(width: 150, height: 150)
        sunNode.zPosition = -18
        worldNode.addChild(sunNode)

        moonNode.texture = PixelArtFactory.moon()
        moonNode.size = CGSize(width: 96, height: 96)
        moonNode.zPosition = -18
        moonNode.isHidden = true
        worldNode.addChild(moonNode)

        nightShade.color = UIColor(red: 0.02, green: 0.04, blue: 0.16, alpha: 1)
        nightShade.size = CGSize(width: size.width * 2, height: size.height * 2)
        nightShade.zPosition = 40
        nightShade.alpha = 0
        cameraNode.addChild(nightShade)
    }

    /// The sun arcs from off the left edge to off the right edge over the
    /// surface; the moon takes its place at night and the light fades down and
    /// back up through the day.
    private func updateSky(_ dt: Double) {
        dayTime = (dayTime + dt).truncatingRemainder(dividingBy: Sky.dayLength)
        let cycle = dayTime / Sky.dayLength
        let horizon = World.yTop(forRow: World.surfaceRow)
        let travel = World.widthPoints + 260
        let rise: CGFloat = 470

        let night = nightAmount(cycle)
        nightShade.alpha = night * 0.38
        skyNode.color = UIColor(red: 0.30, green: 0.34, blue: 0.55, alpha: 1)
        skyNode.colorBlendFactor = night * 0.85

        if cycle < Sky.daylight {
            let t = CGFloat(cycle / Sky.daylight)
            sunNode.position = CGPoint(x: -130 + t * travel, y: horizon + sin(.pi * t) * rise)
            sunNode.isHidden = false
            moonNode.isHidden = true
        } else {
            let t = CGFloat((cycle - Sky.daylight) / (1 - Sky.daylight))
            moonNode.position = CGPoint(x: -110 + t * travel, y: horizon + sin(.pi * t) * rise * 0.8)
            moonNode.isHidden = false
            sunNode.isHidden = true
        }

        // The cave behind the tunnels darkens to blue with depth.
        backdropNode.color = backdropColor(forDepth: World.feet(forY: cameraNode.position.y))
    }

    /// The original's intro after New Game. The iris has already opened on the
    /// surface, so the mother ship carries the pod in from the left of the
    /// screen, lowers it out of its belly onto the ground and leaves to the
    /// right; then the HUD comes in and Mr. Natas calls a moment later.
    private func startIntro() {
        introRunning = true
        introTime = 0
        introPodX = podNode.position.x
        podNode.isHidden = true
        velocity = .zero
        grounded = false
        if let ship = shipNode {
            ship.isHidden = false
            ship.position = CGPoint(x: -ship.size.width, y: shipPark.y)
        }
    }

    private func updateIntro(_ dt: Double) {
        guard introRunning else { return }
        introTime += dt
        let shipIn: (start: Double, end: Double) = (0.30, 0.80)
        let drop: (start: Double, end: Double) = (0.80, 1.12)
        let leave: (start: Double, end: Double) = (1.12, 1.70)

        if let ship = shipNode {
            ship.isHidden = false
            if introTime < shipIn.start {
                ship.position = CGPoint(x: -ship.size.width, y: shipPark.y)
            } else if introTime < shipIn.end {
                let t = CGFloat(smoothStep((introTime - shipIn.start) / (shipIn.end - shipIn.start)))
                ship.position = CGPoint(x: -ship.size.width + (introPodX + ship.size.width) * t,
                                        y: shipPark.y)
            } else if introTime < leave.start {
                ship.position = CGPoint(x: introPodX, y: shipPark.y)
            } else if introTime < leave.end {
                let t = CGFloat(smoothStep((introTime - leave.start) / (leave.end - leave.start)))
                let out = World.widthPoints + ship.size.width
                ship.position = CGPoint(x: introPodX + (out - introPodX) * t, y: shipPark.y)
            } else {
                // The ship goes back to its place in the sky above the mine.
                ship.position = shipPark
            }
        }

        // The pod is lowered out of the ship's belly to the ground.
        let rest = CGPoint(x: introPodX,
                           y: World.yTop(forRow: World.surfaceRow) + Tuning.podHalfHeight)
        if introTime >= drop.start {
            podNode.isHidden = false
            let t = CGFloat(smoothStep((introTime - drop.start) / (drop.end - drop.start)))
            let belly = shipPark.y - (shipNode?.size.height ?? 53) - Tuning.podHalfHeight
            podNode.position = CGPoint(x: introPodX, y: belly + (rest.y - belly) * t)
        }

        if introTime >= leave.end {
            introRunning = false
            podNode.isHidden = false
            podNode.position = rest
            if let ship = shipNode {
                ship.position = shipPark
                ship.isHidden = false
            }
            model.finishIntro()
        }
    }

    /// Eases a 0...1 transition in and out so nothing starts or stops abruptly.
    private func smoothStep(_ t: Double) -> Double {
        let x = min(1, max(0, t))
        return x * x * (3 - 2 * x)
    }

    /// The original's pod breaks up on screen when its hull gives way.
    private func updatePodBreak() {
        guard model.podBreaking != podBreaking else { return }
        podBreaking = model.podBreaking
        if podBreaking {
            let frames = PixelArtFactory.deathFrames()
            guard frames.count > 1 else { return }
            podNode.removeAction(forKey: "pod")
            podNode.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                                 timePerFrame: 0.05,
                                                                 resize: false,
                                                                 restore: false)),
                        withKey: "pod")
        } else {
            podAnimation = nil
            setPodAnimation(.flying)
        }
    }

    /// 0 in full daylight, rising to 1 once the sun has set.
    private func nightAmount(_ cycle: Double) -> CGFloat {
        let edge = 0.06
        let dusk = Sky.daylight
        if cycle < edge { return CGFloat(1 - cycle / edge) }
        if cycle < dusk { return 0 }
        if cycle < dusk + edge { return CGFloat((cycle - dusk) / edge) }
        if cycle < 1 - edge { return 1 }
        return CGFloat((1 - cycle) / edge)
    }

    private func processCommands() {
        for action in model.input.drain() {
            switch action {
            case .dynamite:
                if model.useConsumable(.dynamite) {
                    detonate(radius: 1.6, selfDamage: 6, bossDamage: 40)
                }
            case .plasticExplosive:
                if model.useConsumable(.plasticExplosive) {
                    detonate(radius: 2.6, selfDamage: 12, bossDamage: 80)
                }
            case .reserveFuel:
                if model.useConsumable(.reserveFuel) {
                    // The original's reserve tank pours 25 litres into the tank.
                    model.addFuel(25)
                    AudioEngine.shared.play(.refuel)
                }
            case .hullRepair:
                if model.useConsumable(.hullRepair) {
                    // The nanobots patch 30 points of hull.
                    model.heal(30)
                    AudioEngine.shared.play(.repair)
                }
            case .teleporter:
                if model.useConsumable(.teleporter) {
                    warpToSurface()
                }
            case .quantumTeleporter:
                if model.useConsumable(.quantumTeleporter) {
                    warpRisky()
                }
            case .respawn:
                placePodAtSurface()
            case .newGame:
                rebuildWorld()
                startIntro()
            }
        }
    }

    // MARK: - Pod physics

    private func stepPhysics(_ dt: Double) {
        let input = model.input.direction
        let step = CGFloat(dt)
        let thrusting = input.dy > 0.25 && model.fuel > 0.01
        let atSurface = isAtSurface

        // Holding down while standing on rock locks the pod over the tile it
        // is cutting, so drilling lines up instead of sliding the pod away.
        let aligned = alignForDrilling(input, step)

        // Vertical: thrust, gravity, or resting on the ground.
        if thrusting {
            // The engine tier is the top speed, as in the original.
            velocity.dy = min(model.topSpeed, velocity.dy + Tuning.thrustUp * step)
            model.consumeFuel(Tuning.thrustFuelPerSecond * dt)
        } else if grounded || aligned != nil {
            velocity.dy = 0
        } else {
            velocity.dy = max(-Tuning.maxFall, velocity.dy - Tuning.gravity * step)
        }

        // Horizontal: instant on the ground, eased in the air, none while locked.
        let targetX = input.dx * model.topSpeed
        if aligned != nil {
            velocity.dx = 0
        } else if grounded {
            velocity.dx = targetX
        } else {
            velocity.dx += (targetX - velocity.dx) * min(1, step * 3)
        }

        if !atSurface {
            model.consumeFuel(Tuning.idleFuelPerSecond * dt)
        }

        // The pod turns to face the ground it cuts, and leans into level
        // flight, as the original's pod sprite does.
        var facing: CGFloat = -input.dx * 0.17
        var drilling = false
        if model.fuel > 0.01, let candidate = drillCandidate(input) {
            let index = MineWorld.index(col: candidate.col, row: candidate.row)
            if candidate.dir.dx > 0 {
                facing = .pi / 2
            } else if candidate.dir.dx < 0 {
                facing = -.pi / 2
            } else {
                facing = 0
            }
            if drillTarget != index {
                clearDrillTarget()
                drillTarget = index
                drillStart = podNode.position
                drillDir = candidate.dir
                digTime = 0
            }
            // The original dig speed is the drill tier in tiles per second,
            // slowed with depth by its depth modifier.
            let depthFraction = min(1, max(0, model.depth / 10_000))
            let depthModifier = 0.1 + 0.9 * (1 - depthFraction)
            let breakTime = max(0.05, 1 / (0.4 * model.drillPower * depthModifier))
            drillProgress += dt / breakTime
            if let aligned {
                podNode.position = aligned
            }
            // The original's pod works its way through the tile it is cutting:
            // the drill rocks it in and out while it drifts deeper into the hole,
            // down or sideways, and it rests in the hole the tile leaves.
            digTime += dt
            let rock = CGFloat(sin(digTime * 2 * .pi * 7.5)) * 1.4
            let axis = drillDir
            let centre = tileCenter(col: candidate.col, row: candidate.row)
            let half = axis.dx != 0 ? Tuning.podHalfWidth : Tuning.podHalfHeight
            let progress = CGFloat(min(1, drillProgress))
            var position = podNode.position
            if axis.dx != 0 {
                let end = centre.x + axis.dx * (tile / 2 - half)
                let reach = min(tile * 1.2, max(0, (end - drillStart.x) * axis.dx))
                position.x = drillStart.x + axis.dx * (reach * progress + rock)
            } else {
                let end = centre.y + axis.dy * (tile / 2 - half)
                let reach = min(tile * 1.2, max(0, (end - drillStart.y) * axis.dy))
                position.y = drillStart.y + axis.dy * (reach * progress + rock)
            }
            podNode.position = position
            if drillProgress >= 0.5 {
                // Halfway through, the original swaps in the partially dug sprite.
                let cut: PixelArtFactory.Cut = input.dy < -0.35 ? .down : (input.dx < 0 ? .left : .right)
                let half = PixelArtFactory.halfway(cut)
                if let node = tileNodes[index], node.texture !== half {
                    node.texture = half
                    node.alpha = 1
                }
            } else {
                tileNodes[index]?.alpha = CGFloat(1 - 0.5 * min(1, drillProgress))
            }
            model.consumeFuel(Tuning.drillFuelPerSecond * dt)
            // Dust lifts out of the hole and chips of dirt fly off the drill.
            digDustTimer -= dt
            if digDustTimer <= 0 {
                digDustTimer = 0.09
                spawnDigDust()
                spawnDirtChips()
            }
            drilling = true
            if drillProgress >= 1 {
                clearDrillTarget()
                breakTile(col: candidate.col, row: candidate.row)
            }
        } else {
            if let aligned { podNode.position = aligned }
            clearDrillTarget()
        }

        podFacing += (facing - podFacing) * min(1, step * 10)
        podNode.zRotation = podFacing

        // Movement against the grid.
        let (moved, landing) = sweep(podNode.position,
                                     dx: velocity.dx * step,
                                     dy: velocity.dy * step)
        podNode.position = moved
        grounded = collides(CGPoint(x: moved.x, y: moved.y - 1.5))

        if landing > Tuning.fallDamageSpeed {
            // A hard landing costs half the fall speed, counted in tiles a second.
            model.damageHull(Double(landing / tile) * 0.5)
            spawnBurst(at: CGPoint(x: moved.x, y: moved.y - 12),
                       color: UIColor(red: 0.6, green: 0.45, blue: 0.3, alpha: 1), count: 8, speed: 120)
            AudioEngine.shared.play(.land)
        }

        flameNode.isHidden = !thrusting || podArtHasFlame
        setDrillLoop(drilling)
        setThrustLoop(thrusting)
        if drilling {
            // The drill comes out once, then keeps cutting.
            if podAnimation != .drilling, podAnimation != .drillOut {
                setPodAnimation(.drillOut)
            }
        } else if thrusting || !atSurface {
            setPodAnimation(.flying)
        } else if podAnimation == nil || podAnimation == .flying
                    || podAnimation == .drilling || podAnimation == .drillOut {
            // Coming to rest at the surface (or a shop) opens the blades.
            setPodAnimation(.opening)
        }

        if model.fuelFraction < 0.15 && !atSurface {
            lowFuelTimer -= dt
            if lowFuelTimer <= 0 {
                lowFuelTimer = 1.4
                AudioEngine.shared.play(.lowFuel, volume: 0.5)
            }
        }

        // The original ends the run when the tank runs dry.
        if model.fuel <= 0 {
            model.outOfFuel()
        }
    }

    /// Moves the body along each axis in one-point steps, stopping at solid tiles.
    /// Returns the new position and the speed of any hard landing.
    private func sweep(_ start: CGPoint, dx: CGFloat, dy: CGFloat) -> (CGPoint, CGFloat) {
        var position = start
        var landing: CGFloat = 0

        var remainingX = dx
        while abs(remainingX) > 0.001 {
            let stepX = max(-1, min(1, remainingX))
            let probe = CGPoint(x: position.x + stepX, y: position.y)
            if collides(probe) {
                velocity.dx = 0
                break
            }
            position = probe
            remainingX -= stepX
        }

        var remainingY = dy
        while abs(remainingY) > 0.001 {
            let stepY = max(-1, min(1, remainingY))
            let probe = CGPoint(x: position.x, y: position.y + stepY)
            if collides(probe) {
                if stepY < 0 {
                    landing = max(landing, -velocity.dy)
                }
                velocity.dy = 0
                break
            }
            position = probe
            remainingY -= stepY
        }
        return (position, landing)
    }

    private func bodyRect(at center: CGPoint) -> CGRect {
        CGRect(x: center.x - Tuning.podHalfWidth, y: center.y - Tuning.podHalfHeight,
               width: Tuning.podHalfWidth * 2, height: Tuning.podHalfHeight * 2)
    }

    private func collides(_ center: CGPoint) -> Bool {
        anyTile(in: bodyRect(at: center).insetBy(dx: 0.5, dy: 0.5)) { $0.isSolid }
    }

    /// True when any grid tile overlapping the rect matches the predicate.
    private func anyTile(in rect: CGRect, matching predicate: (TileKind) -> Bool) -> Bool {
        let e: CGFloat = 0.01
        let cols = World.col(forX: rect.minX + e)...World.col(forX: rect.maxX - e)
        let rows = World.row(forY: rect.maxY - e)...World.row(forY: rect.minY + e)
        for row in rows {
            for col in cols where predicate(world.kind(col: col, row: row)) {
                return true
            }
        }
        return false
    }

    /// The drillable tile the pod is pushing into, and the way it cuts it.
    /// Sideways and downward only; never upward.
    private func drillCandidate(_ input: CGVector) -> (col: Int, row: Int, dir: CGVector)? {
        let position = podNode.position
        let hw = Tuning.podHalfWidth
        let hh = Tuning.podHalfHeight
        var candidates: [(col: Int, row: Int, dir: CGVector)] = []

        // Sideways: only while travelling level, and only against rock the pod can cut.
        if abs(input.dx) > 0.35 && abs(input.dy) < 0.45 {
            let side: CGFloat = input.dx > 0 ? 1 : -1
            let col = World.col(forX: position.x + side * (hw + 2))
            for y in [position.y, position.y + hh - 3, position.y - hh + 3] {
                candidates.append((col: col, row: World.row(forY: y),
                                   dir: CGVector(dx: side, dy: 0)))
            }
        }
        // Downward works from any height, including the surface layer.
        if input.dy < -0.35 {
            let row = World.row(forY: position.y - hh - 2)
            for x in [position.x, position.x - hw + 3, position.x + hw - 3] {
                candidates.append((col: World.col(forX: x), row: row,
                                   dir: CGVector(dx: 0, dy: -1)))
            }
        }
        return candidates.first { world.isDrillable(col: $0.col, row: $0.row) }
    }

    /// Where the pod should sit so its drill is centred on the tile it is cutting.
    /// Sliding happens over a few frames so the pod eases into line instead of
    /// teleporting, and the returned point is used in place of the collision sweep
    /// while drilling so clamping can never shove the pod off its tile.
    private func alignForDrilling(_ input: CGVector, _ step: CGFloat) -> CGPoint? {
        var position = podNode.position
        let hw = Tuning.podHalfWidth
        let hh = Tuning.podHalfHeight
        let alignSpeed: CGFloat = 420

        // Straight down: centre the pod on the column beneath it.
        if input.dy < -0.35 {
            let row = World.row(forY: position.y - hh - 2)
            let col = World.col(forX: position.x)
            if world.isDrillable(col: col, row: row) {
                let targetX = tileCenter(col: col, row: row).x
                let delta = targetX - position.x
                if abs(delta) <= alignSpeed * step {
                    position.x = targetX
                } else {
                    position.x += delta > 0 ? alignSpeed * step : -alignSpeed * step
                }
                return position
            }
        }

        // Sideways: line up with the centre of the row being cut.
        if abs(input.dx) > 0.35 && abs(input.dy) < 0.45 {
            let side: CGFloat = input.dx > 0 ? 1 : -1
            let col = World.col(forX: position.x + side * (hw + 2))
            let row = World.row(forY: position.y)
            if world.isDrillable(col: col, row: row) {
                let targetY = tileCenter(col: col, row: row).y
                let delta = targetY - position.y
                if abs(delta) <= alignSpeed * step {
                    position.y = targetY
                } else {
                    position.y += delta > 0 ? alignSpeed * step : -alignSpeed * step
                }
                return position
            }
        }
        return nil
    }

    private func clearDrillTarget() {
        if let target = drillTarget {
            let col = target % World.cols
            let row = target / World.cols
            if let node = tileNodes[target] {
                node.texture = texture(for: world.tile(col: col, row: row), col: col, row: row)
                node.alpha = 1
            }
        }
        drillTarget = nil
        drillProgress = 0
        digTime = 0
        digDustTimer = 0
    }

    private func setDrillLoop(_ on: Bool) {
        guard on != drillingLoop else { return }
        drillingLoop = on
        AudioEngine.shared.setLoopActive(.drill, on)
    }

    private func setThrustLoop(_ on: Bool) {
        guard on != thrustingLoop else { return }
        thrustingLoop = on
        AudioEngine.shared.setLoopActive(.thruster, on)
    }

    private func stopLoops() {
        setDrillLoop(false)
        setThrustLoop(false)
    }

    // MARK: - Breaking tiles

    private func breakTile(col: Int, row: Int) {
        guard let cell = world.drill(col: col, row: row) else { return }
        handleCleared(cell, col: col, row: row)
    }

    private func handleCleared(_ cell: Tile, col: Int, row: Int) {
        let center = tileCenter(col: col, row: row)
        dropTileNodes(around: col, row: row)
        autosaveDirty = true
        spawnBurst(at: center, color: particleColor(for: cell.kind), count: 6, speed: 90)

        if let ore = cell.ore {
            if model.collect(ore) {
                if ore.isArtifact {
                    floatingText("+$\(ore.value) " + ore.displayName, at: center, color: ore.color)
                } else {
                    // The original pops the ore's cash value in yellow above its name.
                    floatingText("\(ore.value)", at: CGPoint(x: center.x, y: center.y + 12),
                                 color: .yellow)
                    floatingText("+1 " + ore.displayName, at: center, color: ore.color)
                }
                AudioEngine.shared.play(.oreCollect)
            }
        } else if cell.kind == .dirt || cell.kind == .hardRock {
            AudioEngine.shared.play(.drillHit, volume: 0.5)
        }

        switch cell.kind {
        case .gas:
            AudioEngine.shared.play(.gasBurst)
            spawnBurst(at: center, color: particleColor(for: .gas), count: 14, speed: 160)
            if distanceToPod(center) < tile * 1.6 {
                model.damageHull(8)
            }
        case .lava:
            AudioEngine.shared.play(.lavaHiss, volume: 0.6)
            // The original's lava damage: 45 points, cut back by the radiator.
            model.damageHull(45 * (1 - model.heatTolerance))
        default:
            break
        }
    }

    private func detonate(radius: CGFloat, selfDamage: Double, bossDamage: Double) {
        let center = podNode.position
        let originCol = World.col(forX: center.x)
        let originRow = World.row(forY: center.y)
        let reach = Int(ceil(radius))

        for dRow in -reach...reach {
            for dCol in -reach...reach where hypot(CGFloat(dCol), CGFloat(dRow)) <= radius {
                let col = originCol + dCol
                let row = originRow + dRow
                if let cell = world.clear(col: col, row: row) {
                    handleCleared(cell, col: col, row: row)
                }
            }
        }

        spawnExplosion(at: center, radius: radius)
        AudioEngine.shared.play(.explosion)
        velocity.dy = max(velocity.dy, 200)
        grounded = false
        model.damageHull(selfDamage)

        if let node = boss, hypot(node.position.x - center.x, node.position.y - center.y) < 110 {
            damageBoss(bossDamage)
        }
    }

    /// Plays the original's animated blast, falling back to a burst of sparks
    /// when the blast frames are not in the bundle.
    private func spawnExplosion(at point: CGPoint, radius: CGFloat) {
        let set = radius < 2 ? 0 : (radius < 2.4 ? 1 : 2)
        let frames = PixelArtFactory.explosionFrames(set)
        guard frames.count > 1 else {
            spawnBurst(at: point, color: UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1),
                       count: 28, speed: 240)
            return
        }
        let span = radius * tile * 2
        let node = SKSpriteNode(texture: frames[0], size: CGSize(width: span, height: span))
        node.position = point
        node.zPosition = 25
        worldNode.addChild(node)
        node.run(SKAction.sequence([
            SKAction.animate(with: frames, timePerFrame: 0.04, resize: false, restore: false),
            SKAction.removeFromParent(),
        ]))
    }

    private func warpToSurface() {
        spawnBurst(at: podNode.position, color: UIColor(red: 0.68, green: 0.45, blue: 0.98, alpha: 1),
                   count: 20, speed: 160)
        placePodAtSurface()
        AudioEngine.shared.play(.transmission, volume: 0.6)
        model.flash("Matter transmitter: back on the surface")
    }

    /// The original's risky quantum teleport drops the pod at a random spot
    /// above the surface, cargo and all.
    private func warpRisky() {
        spawnBurst(at: podNode.position, color: UIColor(red: 0.68, green: 0.45, blue: 0.98, alpha: 1),
                   count: 20, speed: 160)
        clearDrillTarget()
        velocity = .zero
        grounded = false
        let x = CGFloat.random(in: tile...(World.widthPoints - tile))
        podNode.position = CGPoint(x: x, y: surfaceSpawn.y)
        cameraNode.position = podNode.position
        autosaveDirty = true
        AudioEngine.shared.play(.transmission, volume: 0.6)
        model.flash("Quantum teleport: somewhere above the surface")
    }

    private func distanceToPod(_ point: CGPoint) -> CGFloat {
        hypot(point.x - podNode.position.x, point.y - podNode.position.y)
    }

    // MARK: - Tile rendering

    private func tileCenter(col: Int, row: Int) -> CGPoint {
        CGPoint(x: CGFloat(col) * tile + tile / 2, y: -CGFloat(row) * tile - tile / 2)
    }

    /// Creates and removes tile sprites so only the visible part of the mine is in the scene.
    private func refreshTiles() {
        let center = cameraNode.position
        let halfW = size.width / 2 + tile * 2
        let halfH = size.height / 2 + tile * 2
        let minCol = max(0, World.col(forX: center.x - halfW))
        let maxCol = min(World.cols - 1, World.col(forX: center.x + halfW))
        let minRow = max(0, World.row(forY: center.y + halfH))
        let maxRow = min(World.rows - 1, World.row(forY: center.y - halfH))
        guard minCol <= maxCol, minRow <= maxRow else { return }

        var visible = Set<Int>()
        for row in minRow...maxRow {
            for col in minCol...maxCol {
                let index = MineWorld.index(col: col, row: row)
                let cell = world.tiles[index]
                visible.insert(index)
                if tileNodes[index] == nil {
                    addTileNode(index: index, col: col, row: row, cell: cell)
                }
            }
        }

        var expired: [Int] = []
        for (index, node) in tileNodes where !visible.contains(index) {
            node.removeFromParent()
            expired.append(index)
        }
        for index in expired {
            tileNodes.removeValue(forKey: index)
        }
    }

    private func addTileNode(index: Int, col: Int, row: Int, cell: Tile) {
        let node = SKSpriteNode(texture: texture(for: cell, col: col, row: row),
                                size: CGSize(width: tile, height: tile))
        node.position = tileCenter(col: col, row: row)
        node.zPosition = 1
        worldNode.addChild(node)
        tileNodes[index] = node
    }

    private func texture(for cell: Tile, col: Int, row: Int) -> SKTexture {
        if let ore = cell.ore {
            return PixelArtFactory.ore(ore)
        }
        // The original rolls its dirt and lava variants over five and three.
        let variant = (col * 7 + row * 13) % 5
        switch cell.kind {
        case .dirt:
            if row == World.surfaceRow {
                return PixelArtFactory.surfaceGround(variant, underBuilding: isUnderBuilding(col))
            }
            return PixelArtFactory.dirt(variant)
        case .hardRock:
            return PixelArtFactory.hardRock(variant)
        case .boulder:
            return PixelArtFactory.boulder(variant % 2)
        case .gas:
            return PixelArtFactory.gas()
        case .lava:
            return PixelArtFactory.lava(variant)
        case .bedrock:
            return PixelArtFactory.bedrock()
        case .stalactite:
            return PixelArtFactory.stalactite(variant)
        case .souls:
            return PixelArtFactory.souls(variant)
        case .empty:
            // The sky and the blank boss hall stay open; dug cells get the
            // original's earth-wall backdrop.
            if row < World.surfaceRow || row >= Boss.chamberRow {
                return PixelArtFactory.blank()
            }
            return PixelArtFactory.tunnel(tunnelCode(col: col, row: row))
        }
    }

    /// Which of the original tunnel backdrops belongs in a dug-out cell: one bit
    /// per neighbour, earth on one side and open ground on the other, read
    /// clockwise from the top-left corner the way the original game does.
    private func tunnelCode(col: Int, row: Int) -> Int {
        let offsets = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
        var bits = 0
        for (dCol, dRow) in offsets {
            bits = bits << 1
            if world.kind(col: col + dCol, row: row + dRow) != .empty {
                bits |= 1
            }
        }
        return PixelArtFactory.tunnelTile(bits)
    }

    /// True when a surface column is under one of the buildings, which the
    /// original paves instead of leaving as grass.
    private func isUnderBuilding(_ col: Int) -> Bool {
        for kind in BuildingKind.allCases {
            let footprint = PixelArtFactory.buildingTiles(kind)
            let centre = kind.column + 0.5
            let minCol = Int(floor(centre - footprint.width / 2))
            let maxCol = minCol + Int(footprint.width) - 1
            if col >= minCol, col <= maxCol { return true }
        }
        return false
    }

    /// Drops the sprite of a cleared tile and of the eight tiles around it, so
    /// the tunnel backdrop and the earth walls around the new hole are redrawn.
    private func dropTileNodes(around col: Int, row: Int) {
        for dRow in -1...1 {
            for dCol in -1...1 {
                let c = col + dCol
                let r = row + dRow
                guard c >= 0, c < World.cols, r >= 0, r < World.rows else { continue }
                let index = MineWorld.index(col: c, row: r)
                tileNodes.removeValue(forKey: index)?.removeFromParent()
            }
        }
    }

    private func particleColor(for kind: TileKind) -> UIColor {
        switch kind {
        case .dirt, .empty:
            return UIColor(red: 0.45, green: 0.33, blue: 0.23, alpha: 1)
        case .hardRock, .boulder:
            return UIColor(red: 0.5, green: 0.5, blue: 0.56, alpha: 1)
        case .gas:
            return UIColor(red: 0.4, green: 0.9, blue: 0.5, alpha: 1)
        case .lava:
            return UIColor(red: 1, green: 0.5, blue: 0.15, alpha: 1)
        case .bedrock, .stalactite, .souls:
            return .gray
        }
    }

    private func spawnBurst(at point: CGPoint, color: UIColor, count: Int, speed: CGFloat) {
        for _ in 0..<count {
            let particle = SKSpriteNode(texture: PixelArtFactory.particle(), size: CGSize(width: 4, height: 4))
            particle.color = color
            particle.colorBlendFactor = 1
            particle.position = point
            particle.zPosition = 30
            worldNode.addChild(particle)

            let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
            let magnitude = CGFloat.random(in: speed * 0.4...speed)
            let move = SKAction.moveBy(x: cos(angle) * magnitude * 0.35,
                                       y: sin(angle) * magnitude * 0.35,
                                       duration: 0.5)
            let fade = SKAction.fadeOut(withDuration: 0.5)
            let drop = SKAction.moveBy(x: 0, y: -26, duration: 0.5)
            particle.run(SKAction.sequence([SKAction.group([move, fade, drop]), SKAction.removeFromParent()]))
        }
    }

    /// Grey dust that lifts out of the hole while the drill is cutting.
    private func spawnDigDust() {
        let dust = SKSpriteNode(texture: PixelArtFactory.smoke(), size: CGSize(width: 16, height: 16))
        dust.alpha = 0.8
        dust.position = CGPoint(x: podNode.position.x + CGFloat.random(in: -5...5),
                                y: podNode.position.y + CGFloat.random(in: -4...4))
        dust.zPosition = 29
        worldNode.addChild(dust)

        let drift = CGFloat.random(in: -12...12)
        let lift = SKAction.moveBy(x: drift, y: CGFloat.random(in: 28...42), duration: 0.7)
        let fade = SKAction.fadeOut(withDuration: 0.7)
        dust.run(SKAction.sequence([SKAction.group([lift, fade]), SKAction.removeFromParent()]))
    }

    /// Little chips of dirt the drill throws out around the pod.
    private func spawnDirtChips() {
        let frames = PixelArtFactory.chunkFrames()
        for _ in 0..<3 {
            let chip = SKSpriteNode(texture: frames.randomElement(), size: CGSize(width: 6, height: 6))
            chip.position = CGPoint(x: podNode.position.x + CGFloat.random(in: -6...6),
                                    y: podNode.position.y + CGFloat.random(in: -6...6))
            chip.zPosition = 29
            chip.zRotation = CGFloat.random(in: 0..<(2 * CGFloat.pi))
            worldNode.addChild(chip)

            let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
            let throwOut = SKAction.moveBy(x: cos(angle) * 28, y: sin(angle) * 28, duration: 0.25)
            let fall = SKAction.moveBy(x: 0, y: -32, duration: 0.4)
            let fade = SKAction.fadeOut(withDuration: 0.4)
            chip.run(SKAction.sequence([throwOut,
                                        SKAction.group([fall, fade]),
                                        SKAction.removeFromParent()]))
        }
    }

    private func floatingText(_ text: String, at point: CGPoint, color: UIColor) {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = text
        label.fontSize = 11
        label.fontColor = color
        label.position = point
        label.zPosition = 40
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 36, duration: 0.9)
        let fade = SKAction.fadeOut(withDuration: 0.9)
        label.run(SKAction.sequence([SKAction.group([rise, fade]), SKAction.removeFromParent()]))
    }

    // MARK: - Camera

    private func updateCamera(_ dt: Double) {
        let target = podNode.position
        let blend = CGFloat(min(1, dt * 8))
        var position = cameraNode.position
        position.x += (target.x - position.x) * blend
        position.y += (target.y - position.y) * blend

        let halfW = size.width / 2
        let halfH = size.height / 2
        let minX = halfW
        let maxX = World.widthPoints - halfW
        if maxX >= minX {
            position.x = min(max(position.x, minX), maxX)
        } else {
            position.x = World.widthPoints / 2
        }
        position.y = min(max(position.y, -(World.heightPoints - halfH)), halfH)
        cameraNode.position = position
    }

    // MARK: - Telemetry and surface

    private func updateTelemetry(_ dt: Double) {
        telemetryTimer -= dt
        guard telemetryTimer <= 0 else { return }
        telemetryTimer = 0.1

        let position = podNode.position
        let atSurface = isAtSurface
        let depth = World.feet(forY: position.y)
        model.updateDepth(depth, atSurface: atSurface)
        model.setNearBuilding(nearBuilding(atSurface: atSurface, x: position.x))
        model.checkTransmission(depth: depth)

        if atSurface && autosaveDirty {
            autosaveDirty = false
            model.storeWorld(seed: world.seed, mined: world.minedList)
        }
    }

    private func nearBuilding(atSurface: Bool, x: CGFloat) -> BuildingKind? {
        guard atSurface else { return nil }
        return BuildingKind.allCases.first { kind in
            let footprint = PixelArtFactory.buildingTiles(kind)
            let centre = (kind.column + 0.5) * tile
            return abs(x - centre) < footprint.width * tile / 2 + 12
        }
    }

    // MARK: - Boss

    private func updateBoss(_ dt: Double) {
        let podRow = World.row(forY: podNode.position.y)

        if boss != nil, podRow < Boss.chamberRow - 4 {
            boss?.removeFromParent()
            boss = nil
            model.clearBoss()
        }
        if boss == nil, !model.save.defeatedBoss, podRow >= Boss.chamberRow {
            spawnBoss()
        }
        guard let node = boss else { return }

        bossTime += dt
        bossStrikeCooldown = max(0, bossStrikeCooldown - dt)
        bossRamCooldown = max(0, bossRamCooldown - dt)

        // The guardian drifts toward the pod and bobs through the hall.
        let podPosition = podNode.position
        let step = CGFloat(dt)
        let halfBoss: CGFloat = 48
        let dx = podPosition.x - node.position.x
        var x = node.position.x + max(-120, min(120, dx * 1.2)) * step
        x = min(max(x, halfBoss), World.widthPoints - halfBoss)
        let midY = (chamberTop + chamberBottom) / 2
        let amplitude = (chamberTop - chamberBottom) / 2 - 70
        let y = midY + CGFloat(sin(bossTime * 1.4)) * amplitude
        node.position = CGPoint(x: x, y: y)
        node.xScale = dx < 0 ? -1 : 1

        let bossRect = CGRect(x: node.position.x - 44, y: node.position.y - 44, width: 88, height: 88)
        guard bossRect.intersects(bodyRect(at: podPosition)) else { return }

        if bossStrikeCooldown <= 0 {
            bossStrikeCooldown = 1.2
            model.damageHull(Boss.contactDamage)
            let away: CGFloat = podPosition.x < node.position.x ? -1 : 1
            velocity = CGVector(dx: away * 320, dy: 160)
            AudioEngine.shared.play(.bossHit, volume: 0.6)
        }

        let input = model.input.direction
        if bossRamCooldown <= 0, hypot(input.dx, input.dy) > 0.3 {
            bossRamCooldown = 0.6
            spawnBurst(at: podPosition, color: UIColor(red: 0.8, green: 0.5, blue: 1, alpha: 1),
                       count: 10, speed: 140)
            AudioEngine.shared.play(.drillHit)
            damageBoss(22 * model.drillPower)
        }
    }

    private func spawnBoss() {
        // The original guardian is a 150x200 sprite: three tiles wide, four tall.
        let node = SKSpriteNode(texture: PixelArtFactory.boss(), size: CGSize(width: 90, height: 120))
        node.position = CGPoint(x: World.widthPoints / 2, y: (chamberTop + chamberBottom) / 2)
        node.zPosition = 15
        worldNode.addChild(node)
        let walk = PixelArtFactory.bossWalkFrames()
        if walk.count > 1 {
            node.run(SKAction.repeatForever(SKAction.animate(with: walk,
                                                                timePerFrame: 0.12,
                                                                resize: false,
                                                                restore: true)),
                     withKey: "walk")
        }
        boss = node
        bossHP = Boss.health
        bossTime = 0
        model.setBossHealth(bossHP)
        model.flash("Something huge is waking in the hall below")
        AudioEngine.shared.play(.bossHit)
    }

    private func damageBoss(_ amount: Double) {
        guard boss != nil, !model.save.defeatedBoss else { return }
        bossHP = max(0, bossHP - amount)
        model.setBossHealth(bossHP)
        if bossHP <= 0 {
            defeatBoss()
        }
    }

    private func defeatBoss() {
        guard let node = boss else { return }
        spawnBurst(at: node.position, color: UIColor(red: 0.7, green: 0.3, blue: 1, alpha: 1),
                   count: 60, speed: 340)
        node.removeFromParent()
        boss = nil
        model.clearBoss()
        model.defeatBoss(bounty: Boss.bounty)
    }
}
