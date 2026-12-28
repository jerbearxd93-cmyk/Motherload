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
    /// The fitted shop parts worn on the pod: the drill tip in its tier's
    /// metal, the hull plating of the fitted hull and the faint rim of the
    /// top energy-shielded hull.
    private let drillTipNode = SKSpriteNode()
    private let hullPlateNode = SKSpriteNode()
    private let hullRimNode = SKSpriteNode()
    private let nanobotSwarm = SKNode()
    /// The upgrade tiers the pod's look was last dressed for.
    private var shownDrillTier = -1
    private var shownHullTier = -1
    private var shownEngineTier = -1
    /// True while the pod plays a clip of its own — its break-up or a warp —
    /// so the fitted parts step out of the way of those frames.
    private var podPartsHidden = false
    /// The pod's lamp glow on the rock around it deep in the mine.
    private let lampGlowNode = SKSpriteNode()
    /// The soft warm glows over unbroken lava pockets close to the pod: a
    /// small pool of nodes reused as the pod flies past, lighting the rock
    /// around a hot pocket before the drill breaks into it.
    private var lavaGlowNodes: [SKSpriteNode] = []
    private var lavaGlowTime: Double = 0
    /// The soft oval shadow the pod casts on the floor beneath it: it follows
    /// the pod, shrinking and fading as the pod rises away from the floor.
    private let podShadowNode = SKSpriteNode()
    /// The lamp's uneven flicker while the hull is under its warning level:
    /// how long until its brightness changes again and how brightly it burns.
    private var lampFlickerTimer: Double = 0
    private var lampFlickerLevel: CGFloat = 1
    /// How strong the lamp glow is right now, so the drifting dust stays
    /// inside its light.
    private var lampGlowLevel: CGFloat = 0
    /// One pale speck of rock dust floating in the lamp glow: it wanders a
    /// short way over its life, fades in and out, then returns nearby.
    private struct DustMote {
        let node: SKSpriteNode
        var position: CGPoint
        var drift: CGVector
        var phase: Double
        var age: Double
        var life: Double
    }
    private var dustMotes: [DustMote] = []
    private var moteTime: Double = 0
    private var tileNodes: [Int: SKSpriteNode] = [:]
    private var boss: SKSpriteNode?
    /// The small warm window and sign glows on the shop buildings, grouped by
    /// building, lit as night falls over the surface.
    private var shopGlows: [(kind: BuildingKind, nodes: [SKSpriteNode])] = []
    /// How brightly each shop's glows are raised above the rest while the pod
    /// rests beside it at night: eased toward 1 for that shop, 0 for others.
    private var shopFocus: [BuildingKind: CGFloat] = [:]
    private let skyNode = SKSpriteNode()
    private let backdropNode = SKSpriteNode()
    private let sunNode = SKSpriteNode()
    private let moonNode = SKSpriteNode()
    /// The scatter of small stars above the surface, faded in at night.
    private let starsNode = SKNode()
    /// The few stars that twinkle at night: each with its steady brightness,
    /// its own phase and how quickly it varies, so the timing is uneven.
    private var twinkleStars: [(node: SKSpriteNode, base: CGFloat,
                                phase: Double, speed: Double)] = []
    private var twinkleTime: Double = 0
    /// The warm band along the horizon as the sun rises and sets.
    private let horizonGlowNode = SKSpriteNode()
    private let nightShade = SKSpriteNode()
    /// The soft dark vignette around the screen edge deep in the mine: it
    /// deepens with depth and leaves the pod and its lamp clear in the middle.
    private let depthVignetteNode = SKSpriteNode()
    /// The soft red rim around the screen edge as the pod's hull is hit: it
    /// flashes in at once and fades away within half a second, strongest for
    /// a heavy hit, and stays clear of the pod in the middle.
    private let damageRimNode = SKSpriteNode()
    private let damageRimLength: Double = 0.5
    private var damageRimTime: Double = 0
    private var damageRimStrength: CGFloat = 0
    /// The pale sheet of lightning across the whole screen at night: it
    /// flashes on for a fraction of a second and fades straight back.
    private let lightningFlashNode = SKSpriteNode()
    /// How long a lightning flash lasts from its peak back to nothing.
    private let lightningFlashDuration: Double = 0.3
    private var lightningFlashTime: Double = 0
    /// How long until the next sheet of lightning over the night sky.
    private var lightningTimer: Double = Double.random(in: 6...14)
    /// How long until the thunder roll follows the flash, or 0 for none.
    private var thunderDelay: Double = 0
    private var dayTime: Double = 0

    private let tile = World.tile
    /// How far the camera zooms into the mine: at 0.85 the phone shows about
    /// fifteen tiles across, so the pod, the buildings and the rock fill the
    /// screen instead of the whole town fitting on it at once.
    private let cameraZoom: CGFloat = 0.85
    private var velocity = CGVector.zero
    private var grounded = false
    private var drillTarget: Int?
    /// The warm outline over the tile the drill is about to bite, and how long
    /// it has been on screen so its pulse can follow it.
    private var drillHintNode: SKShapeNode?
    private var drillHintTime: Double = 0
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
    /// The pod's exhaust while it flies: how long until the next puff, and
    /// which way it last faced so a turn back the other way puffs once.
    private var exhaustTimer: Double = 0
    private var exhaustSide: Int = 0
    private var telemetryTimer: Double = 0
    private var autosaveDirty = false
    /// True when the pod was put back at the surface by a run's start or a
    /// respawn, so coming back up does not chime as a dive does.
    private var suppressSurfaceChime = false
    private var lastTime: TimeInterval = 0

    /// The camera's jolt after a blast: how long it still runs, how long it
    /// started at, and how far it pushes the camera at the start.
    private var shakeTime: Double = 0
    private var shakeLength: Double = 0
    private var shakeStrength: CGFloat = 0

    /// A charge set off and burning its fuse: how long the fuse still burns,
    /// the blast it will set off, and the fuse spitting sparks at the pod.
    private var fuseTime: Double = 0
    private var fuseRadius: CGFloat = 0
    private var fuseSelfDamage: Double = 0
    private var fuseBossDamage: Double = 0
    private var fuseSparkTimer: Double = 0
    private var fuseSpark: SKNode? = nil

    /// The yellow NEW DEPTH line popped over the pod as the run passes the
    /// deepest depth reached before.
    private var depthToastNode: SKLabelNode? = nil

    /// True once the pickup that filled the last free space in the cargo bay
    /// has popped its CARGO FULL line, cleared once the bay has room again.
    private var cargoFullTold = false

    /// True once the low hull warning has popped for the hull falling under
    /// its warning level, cleared again once the hull is back above it.
    private var hullLowTold = false

    /// How long until the next rare ore near the pod catches the light.
    private var oreGlintTimer: Double = 0

    /// How long until the next bubbling tick from a lava pocket near the pod.
    private var lavaTickTimer: Double = 0

    /// How long until the next puff of gas seeps from a pocket near the pod,
    /// and how long until the next soft hiss from one right beside it.
    private var gasSeepTimer: Double = Double.random(in: 0.6...1.4)
    private var gasHissTimer: Double = Double.random(in: 1.2...2.4)

    /// How long until the next faint cave drip falls deep in the mine.
    private var caveDripTimer: Double = 0

    /// How long until the next soft gust of night wind sighs over the surface.
    private var nightWindTimer: Double = Double.random(in: 4.5...9.5)

    /// How long until the low hull gives its next soft low creak.
    private var hullCreakTimer: Double = Double.random(in: 1.8...3.6)

    /// How long until the next soft cricket chirp over the night surface.
    private var cricketTimer: Double = Double.random(in: 2.5...6.5)

    /// How long until the next wisp of heat shimmers over a lava pocket.
    private var shimmerTimer: Double = 0

    /// How long until the next tiny ember lifts off a lava pocket near the pod.
    private var lavaEmberTimer: Double = 0

    /// How long until the next tremor rolls through the deep mine, how long
    /// the one running still lasts, and how long until it next sheds dust and
    /// pebbles from the roof of the tunnel.
    private var quakeTimer: Double = Double.random(in: 14...30)
    private var quakeTime: Double = 0
    private var quakeLength: Double = 0
    private var quakeDustTimer: Double = 0

    /// Only the running mine advances the delay on each pocket.
    private var pendingGas: [(index: Int, delay: Double)] = []

    /// True while the drill is pushed into a solid boulder it cannot cut, so
    /// its thud plays once per blocked attempt and not every frame.
    private var boulderBlocked = false

    private var bossHP: Double = Boss.firstFormHealth
    private var bossTime: Double = 0
    private var bossStrikeCooldown: Double = 0
    private var bossRamCooldown: Double = 0
    /// The attack the guardian used last, so it alternates its two attacks
    /// in each form instead of rolling idle turns between them.
    private var bossLastAttack: BossAction = .walk
    /// The guardian's health bar over its head: the dark backing and the red
    /// fill that drains as the pod's hits land and empties with its first
    /// stage, then refills for its true form.
    private let bossBarNode = SKNode()
    private let bossBarFill = SKSpriteNode()
    private let bossBarWidth: CGFloat = 54

    /// The guardian's two stages: Mr. Natas with his stick, then his true form.
    private enum BossForm: Equatable {
        case natas, trueForm
    }

    /// What the guardian is doing: standing in, wandering, one of its attacks,
    /// or playing its way out.
    private enum BossAction: Equatable {
        case intro, appearing, walk, stick, laser, arm, fireball, dying
    }

    /// The original's guardian clips: how long each runs, when its blow lands
    /// and how far it reaches. Each attack keeps a clear windup before it can
    /// land so the pod has time to read it and fly out of the way.
    private enum BossClip {
        static let intro: Double = 2.4
        static let appear: Double = 2.4
        static let death: Double = 1.4
        static let stick: Double = 2.0
        static let stickHit: Range<Double> = 1.15..<1.45
        static let stickReach: CGFloat = World.tile * 3.0
        static let laser: Double = 3.0
        static let laserRaise: Double = 0.8
        static let laserBeam: Range<Double> = 0.8..<2.6
        static let laserSpin: CGFloat = 75 * .pi / 180
        static let laserReach: CGFloat = World.tile * 8.0
        static let arm: Double = 3.8
        static let armHit: Range<Double> = 1.5..<2.2
        static let armReach: CGFloat = World.tile * 4.0
        static let fireball: Double = 2.4
        static let fireballLaunch: Double = 1.3
        static let fireballSpeed: CGFloat = 220
        static let fireballLife: Double = 2.6
    }

    private var bossForm: BossForm = .natas
    private var bossAction: BossAction? = nil
    private var bossActionTime: Double = 0
    private var bossAttackCooldown: Double = 0
    /// True once the blow has landed (or the fireball left) in this attack.
    private var bossStruck = false
    /// The eye-laser's beam: its heading and which way it sweeps.
    private var bossLaserAngle: CGFloat = 0
    private var bossLaserSpin: CGFloat = 1
    private var bossLaserStruck = false
    /// The true form's arm and the pivot at its shoulder.
    private var bossArm: SKSpriteNode?
    private var bossArmPivot: SKNode?
    /// The eye-laser's beam, drawn while it sweeps.
    private var bossBeam: SKSpriteNode?
    /// The fireballs in the air, each with its heading and time left.
    private var fireballs: [(node: SKSpriteNode, velocity: CGVector, life: Double)] = []

    /// The mother ship and the spot it parks at above the mine.
    private var shipNode: SKSpriteNode?
    private var shipPark = CGPoint.zero
    /// The floating save device high over the middle of the surface, near the
    /// spot the mother ship drops the pod: it saves the run when the pod pulls
    /// up beside it at the probe's own height.
    private var saveDeviceNode: SKNode?
    private var saveDevicePark = CGPoint.zero
    private var saveDeviceTime: Double = 0
    /// How tall the save probe stands over its spot, so the pod has to pull
    /// up to the probe's own height to save and not pass under it.
    private var saveDeviceSpan: CGFloat = 0
    /// The flash of the probe's blue lens as it writes the save: how long it
    /// still shines, how long it started at, and the lens's own glow.
    private var saveFlashTime: Double = 0
    private let saveFlashLength: Double = 0.5
    /// How long until the soft confirmation chime follows the lens flash.
    private var saveChimeDelay: Double = 0
    private var saveLensNode: SKSpriteNode?
    /// True once the pod has been away from the device, so it saves on the
    /// way back to it and not every moment it rests beside it.
    private var saveDeviceReady = false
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
        // SpriteKit applies the camera's scale inverted, so the smaller scale
        // is what draws the scene zoomed out to show about fifteen tiles.
        cameraNode.setScale(1 / cameraZoom)
        buildBackdrop()
        buildSurface()
        buildSky()
        buildPod()
        buildLavaGlow()
        buildBossBar()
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
        buildSaveDevice()
        let ground = World.yTop(forRow: World.surfaceRow)
        for kind in BuildingKind.allCases {
            let footprint = PixelArtFactory.buildingTiles(kind)
            let size = CGSize(width: footprint.width * tile, height: footprint.height * tile)
            let building = SKSpriteNode(texture: PixelArtFactory.building(kind), size: size)
            building.anchorPoint = CGPoint(x: 0.5, y: 0)
            // The newer cut pictures carry their own pads over the soil under
            // the grass edge, so their bottoms sit a touch below the tile top.
            building.position = CGPoint(x: (kind.column + 0.5) * tile,
                                        y: ground - tile * PixelArtFactory.pictureSink(kind))
            building.zPosition = 5

            // The drawn label stays only over buildings the newer art has not
            // replaced: the cut pictures carry their signs themselves.
            if !PixelArtFactory.hasSurfacePicture(kind) {
                let label = SKLabelNode(fontNamed: "Menlo-Bold")
                label.text = kind.displayName.uppercased()
                label.fontSize = 9
                label.fontColor = kind.tint
                label.verticalAlignmentMode = .bottom
                label.position = CGPoint(x: 0, y: size.height + 4)
                building.addChild(label)
            }

            // Warm glows over the building's door and its sign, lit as night
            // falls over the surface: they stay small on the building itself.
            var glows: [SKSpriteNode] = []
            for spot in shopGlowSpots(kind) {
                let glow = SKSpriteNode(texture: PixelArtFactory.lampGlow(),
                                         size: CGSize(width: spot.width, height: spot.height))
                glow.blendMode = .add
                glow.alpha = 0
                glow.position = CGPoint(x: (spot.x - 0.5) * size.width,
                                        y: spot.y * size.height)
                glow.zPosition = 1
                building.addChild(glow)
                glows.append(glow)
            }
            shopGlows.append((kind: kind, nodes: glows))

            worldNode.addChild(building)
        }
    }

    /// The shop the pod is resting beside at the surface, if any: that
    /// building's night glows brighten above the others. None while the menu,
    /// intro or an overlay covers the mine.
    private func focusedShop() -> BuildingKind? {
        guard model.isRunLive, isAtSurface else { return nil }
        let x = podNode.position.x
        for kind in BuildingKind.allCases {
            let footprint = PixelArtFactory.buildingTiles(kind)
            let centre = (kind.column + 0.5) * tile
            if abs(x - centre) < footprint.width * tile / 2 + tile * 0.8 {
                return kind
            }
        }
        return nil
    }

    /// Where the warm window and sign glows sit on each shop building, as
    /// fractions of its picture from the bottom left, with their own small
    /// sizes: the door or window row and the sign plate.
    private func shopGlowSpots(_ kind: BuildingKind)
        -> [(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] {
        switch kind {
        case .fuelStation:
            return [(0.44, 0.44, 40, 34), (0.46, 0.84, 56, 24)]
        case .mineralProcessor:
            return [(0.40, 0.25, 36, 32), (0.43, 0.69, 60, 24)]
        case .junkShop:
            return [(0.31, 0.27, 34, 32), (0.84, 0.70, 56, 28)]
        case .upgradeShop:
            return [(0.28, 0.41, 52, 32), (0.51, 0.43, 48, 26)]
        }
    }

    /// The mother ship the pod launches from, when its art is bundled. It only
    /// shows during the New Game intro: it brings the pod in and leaves.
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
        ship.isHidden = true
        worldNode.addChild(ship)
        shipNode = ship
    }

    /// The newer video's save probe hovering high over the middle of the
    /// surface beside the drop-off: a round metal buoy with a blue lens, a small
    /// pedestal, a dish arm and a tall antenna reaching up toward the top of
    /// the screen. It saves the run when the pod pulls up beside it.
    private func buildSaveDevice() {
        let ground = World.yTop(forRow: World.surfaceRow)
        saveDevicePark = CGPoint(x: World.widthPoints / 2, y: ground + tile * 10.0)
        let device = SKNode()
        device.position = saveDevicePark
        device.zPosition = 6

        // The drawn save probe: its five frames turn the lower rotor through
        // the loop, at the same tile scale as the surface buildings.
        let probeFrames = PixelArtFactory.saveProbeFrames()
        if let first = probeFrames.first {
            let pixels = first.size()
            let size = CGSize(width: pixels.width * tile / 52,
                              height: pixels.height * tile / 52)
            let picture = SKSpriteNode(texture: first, size: size)
            picture.anchorPoint = CGPoint(x: 0.5, y: 0)
            if probeFrames.count > 1 {
                picture.run(SKAction.repeatForever(
                    SKAction.animate(with: probeFrames, timePerFrame: 0.09,
                                     resize: false, restore: false)))
            }
            device.addChild(picture)
            saveDeviceSpan = size.height
            // The blue lens sits in the middle of the probe's round body, a
            // little left of centre and a third of the way up from its foot.
            addSaveLens(to: device,
                        at: CGPoint(x: (0.412 - 0.5) * size.width,
                                    y: 0.348 * size.height),
                        side: 34 * tile / 52)
            worldNode.addChild(device)
            saveDeviceNode = device
            return
        }

        let metal = UIColor(red: 0.55, green: 0.58, blue: 0.60, alpha: 1)
        let metalDark = UIColor(red: 0.31, green: 0.33, blue: 0.35, alpha: 1)
        let metalLight = UIColor(red: 0.76, green: 0.78, blue: 0.80, alpha: 1)
        let radius = tile * 1.45

        // The pedestal under the buoy, with its collar and skids.
        let collar = SKShapeNode(rectOf: CGSize(width: tile * 1.30, height: 6))
        collar.fillColor = metal
        collar.strokeColor = metalDark
        collar.lineWidth = 1
        collar.position = CGPoint(x: 0, y: -radius + 1)
        device.addChild(collar)

        let pedestal = SKShapeNode()
        let stem = CGMutablePath()
        stem.move(to: CGPoint(x: -tile * 0.55, y: -radius))
        stem.addLine(to: CGPoint(x: tile * 0.55, y: -radius))
        stem.addLine(to: CGPoint(x: tile * 0.38, y: -radius - tile * 0.95))
        stem.addLine(to: CGPoint(x: -tile * 0.38, y: -radius - tile * 0.95))
        stem.closeSubpath()
        pedestal.path = stem
        pedestal.fillColor = metal
        pedestal.strokeColor = metalDark
        pedestal.lineWidth = 1.5
        device.addChild(pedestal)

        for side in [-1.0, 1.0] as [CGFloat] {
            let skid = SKShapeNode(rectOf: CGSize(width: 9, height: 5), cornerRadius: 2)
            skid.fillColor = metalDark
            skid.strokeColor = .clear
            skid.position = CGPoint(x: side * tile * 0.28, y: -radius - tile * 0.95 - 1)
            device.addChild(skid)
        }

        // The round metal buoy: the body, a lit side and its rim.
        let shell = SKShapeNode(circleOfRadius: radius)
        shell.fillColor = metal
        shell.strokeColor = metalDark
        shell.lineWidth = 2.5
        device.addChild(shell)

        let shade = SKShapeNode(circleOfRadius: radius * 0.82)
        shade.fillColor = metalLight
        shade.strokeColor = .clear
        shade.alpha = 0.35
        shade.position = CGPoint(x: -radius * 0.12, y: radius * 0.12)
        device.addChild(shade)

        // The buoy's blue lens with its dark iris and a glint.
        let lens = SKShapeNode(circleOfRadius: radius * 0.42)
        lens.fillColor = UIColor(red: 0.44, green: 0.62, blue: 0.86, alpha: 1)
        lens.strokeColor = metalDark
        lens.lineWidth = 2
        device.addChild(lens)

        let iris = SKShapeNode(circleOfRadius: radius * 0.22)
        iris.fillColor = UIColor(red: 0.16, green: 0.24, blue: 0.42, alpha: 1)
        iris.strokeColor = .clear
        device.addChild(iris)

        let glint = SKShapeNode(circleOfRadius: radius * 0.09)
        glint.fillColor = UIColor(white: 0.96, alpha: 0.85)
        glint.strokeColor = .clear
        glint.position = CGPoint(x: -radius * 0.12, y: radius * 0.13)
        device.addChild(glint)

        // The tall antenna reaching up toward the top of the screen.
        let antenna = SKShapeNode(rectOf: CGSize(width: 2.5, height: tile * 2.0))
        antenna.fillColor = metalLight
        antenna.strokeColor = .clear
        antenna.position = CGPoint(x: 0, y: radius + tile * 1.0)
        device.addChild(antenna)

        let tip = SKShapeNode(circleOfRadius: 2.5)
        tip.fillColor = metalLight
        tip.strokeColor = .clear
        tip.position = CGPoint(x: 0, y: radius + tile * 2.0 + 2)
        device.addChild(tip)

        // The dish arm on the right side of the buoy.
        let arm = SKShapeNode(rectOf: CGSize(width: tile * 1.05, height: 2.5))
        arm.fillColor = metalLight
        arm.strokeColor = .clear
        arm.position = CGPoint(x: radius + tile * 0.5, y: tile * 0.22)
        device.addChild(arm)

        let dish = SKShapeNode(circleOfRadius: tile * 0.24)
        dish.fillColor = metal
        dish.strokeColor = metalDark
        dish.lineWidth = 1
        dish.position = CGPoint(x: radius + tile * 1.05 + 3, y: tile * 0.22)
        device.addChild(dish)

        // A short aerial on the other side, as the probe has beside its lens.
        let sideAerial = SKShapeNode(rectOf: CGSize(width: 2.5, height: tile * 0.8))
        sideAerial.fillColor = metalLight
        sideAerial.strokeColor = .clear
        sideAerial.position = CGPoint(x: radius + tile * 0.1, y: tile * 0.55)
        device.addChild(sideAerial)

        // The hover glow under the pedestal pulses so it reads as floating.
        let glow = SKShapeNode(ellipseOf: CGSize(width: tile * 1.3, height: 8))
        glow.fillColor = UIColor(red: 0.62, green: 0.80, blue: 1.0, alpha: 0.30)
        glow.strokeColor = .clear
        glow.position = CGPoint(x: 0, y: -radius - tile * 1.15)
        glow.name = "saveGlow"
        device.addChild(glow)

        saveDeviceSpan = radius + tile * 2.0 + 4
        addSaveLens(to: device, at: .zero, side: radius * 0.95)
        worldNode.addChild(device)
        saveDeviceNode = device
    }

    /// Adds the soft blue glow over the probe's lens: it shines quietly as
    /// the lens's usual light and flashes bright as the save is written.
    private func addSaveLens(to device: SKNode, at point: CGPoint, side: CGFloat) {
        let lens = SKSpriteNode(texture: PixelArtFactory.glow(),
                                 size: CGSize(width: side, height: side))
        lens.name = "saveLens"
        lens.color = UIColor(red: 0.62, green: 0.84, blue: 1.0, alpha: 1)
        lens.colorBlendFactor = 1
        lens.alpha = 0.25
        lens.position = point
        lens.zPosition = 1
        device.addChild(lens)
        saveLensNode = lens
    }

    /// Bobs the save device over its spot, pulses its glow and flashes the
    /// lens bright for a moment when it writes the save.
    private func updateSaveDevice(_ dt: Double) {
        guard let device = saveDeviceNode else { return }
        // The probe's bobbing, flash and confirmation chime belong to the live
        // run: any menu or overlay pauses them where they stand.
        guard model.isRunLive else { return }
        saveDeviceTime += dt
        device.position.y = saveDevicePark.y + CGFloat(sin(saveDeviceTime * 2.0)) * 3
        if let glow = device.childNode(withName: "saveGlow") {
            glow.alpha = CGFloat(0.55 + 0.35 * sin(saveDeviceTime * 4.0))
        }
        if let lens = saveLensNode {
            if saveFlashTime > 0 {
                saveFlashTime = max(0, saveFlashTime - dt)
                let t = CGFloat(saveFlashTime / saveFlashLength)
                lens.alpha = 0.25 + 0.65 * t * t
                lens.setScale(1 + 0.35 * t)
            } else {
                lens.alpha = 0.22 + 0.08 * CGFloat(0.5 + 0.5 * sin(saveDeviceTime * 3.0))
                lens.setScale(1)
            }
        }
        // The confirmation chime follows the lens flash a moment later.
        if saveChimeDelay > 0 {
            saveChimeDelay -= dt
            if saveChimeDelay <= 0 {
                saveChimeDelay = 0
                AudioEngine.shared.play(.saveChime, volume: 0.5)
            }
        }
    }

    /// The soft warm glows over unbroken lava pockets close to the pod: a few
    /// reusable nodes that sit over the tiles and behind the pod, dimmed and
    /// reused as the pod flies past.
    private func buildLavaGlow() {
        for _ in 0..<8 {
            let glow = SKSpriteNode(texture: PixelArtFactory.lavaGlow())
            glow.size = CGSize(width: tile * 2.6, height: tile * 2.6)
            glow.blendMode = .add
            glow.alpha = 0
            glow.zPosition = 1.5
            glow.isHidden = true
            worldNode.addChild(glow)
            lavaGlowNodes.append(glow)
        }
    }

    private func buildPod() {
        // The lamp lights the rock around the pod deep in the mine: a soft
        // pool of warm light over the tiles and behind the pod itself.
        lampGlowNode.texture = PixelArtFactory.lampGlow()
        lampGlowNode.size = CGSize(width: 260, height: 260)
        lampGlowNode.blendMode = .add
        lampGlowNode.alpha = 0
        lampGlowNode.zPosition = 2
        lampGlowNode.isHidden = true
        worldNode.addChild(lampGlowNode)

        // The warm outline that marks the tile the drill is about to bite: it
        // sits over the tiles and the lamp glow, below the pod's shadow and
        // the pod itself, and hides whenever no tile is in the drill's reach.
        let hint = SKShapeNode(rectOf: CGSize(width: tile - 4, height: tile - 4),
                               cornerRadius: 3)
        hint.fillColor = UIColor(red: 1, green: 0.86, blue: 0.35, alpha: 0.14)
        hint.strokeColor = UIColor(red: 1, green: 0.86, blue: 0.35, alpha: 1)
        hint.lineWidth = 2.5
        hint.zPosition = 4
        hint.isHidden = true
        worldNode.addChild(hint)
        drillHintNode = hint

        // The pod's shadow on the floor below it sits above the tiles and the
        // lamp glow and below the pod itself.
        podShadowNode.texture = PixelArtFactory.podShadow()
        podShadowNode.size = CGSize(width: 34, height: 13)
        podShadowNode.zPosition = 19
        podShadowNode.alpha = 0
        podShadowNode.isHidden = true
        worldNode.addChild(podShadowNode)

        // A few pale specks of rock dust drift slowly in the lamp's glow
        // around the pod, each fading in and out as it wanders.
        for _ in 0..<8 {
            let side = CGFloat.random(in: 1.5...2.4)
            let mote = SKSpriteNode(texture: PixelArtFactory.particle(),
                                    size: CGSize(width: side, height: side))
            mote.color = UIColor(red: 0.9, green: 0.87, blue: 0.78, alpha: 1)
            mote.colorBlendFactor = 1
            mote.blendMode = .add
            mote.alpha = 0
            mote.zPosition = 3
            mote.isHidden = true
            worldNode.addChild(mote)
            dustMotes.append(DustMote(node: mote, position: .zero, drift: .zero,
                                      phase: 0, age: 0, life: 0))
        }

        podNode.texture = PixelArtFactory.pod()
        // True when the original pod frames stand in for the procedural pod.
        podArtHasFlame = PixelArtFactory.podFrames().count > 1
        // The pod art sits a little right of its frame's centre: anchoring
        // the sprite on the body's own middle lines the craft up with its
        // collision box and centres it in the single-tile shafts it cuts.
        podNode.anchorPoint = CGPoint(x: podArtHasFlame ? 45.0 / 70.0 : 0.5, y: 0.5)
        // The pod sits nicely in the single-tile shafts it digs: a tile and a
        // half across, so its rim only slips a little over the dirt at the
        // sides of the hole while it cuts, with its rig sized to match.
        podNode.size = CGSize(width: 44, height: 44)
        podNode.zPosition = 20
        worldNode.addChild(podNode)

        flameNode.texture = PixelArtFactory.glow()
        flameNode.size = CGSize(width: 22, height: 22)
        flameNode.color = UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1)
        flameNode.colorBlendFactor = 1
        // The flame stays under the pod's own thruster in the centred art.
        flameNode.position = CGPoint(x: podArtHasFlame ? 0.3 : 0, y: -24)
        flameNode.zPosition = -1
        flameNode.isHidden = true

        // A bundled thruster.png strip animates; without one the procedural glow stands in.
        let frames = PixelArtFactory.animation("thruster",
                                               frames: 3,
                                               fallback: PixelArtFactory.glow())
        if frames.count > 1 {
            flameUsesArt = true
            flameNode.colorBlendFactor = 0
            flameNode.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                                    timePerFrame: 0.08,
                                                                    resize: false,
                                                                    restore: true)))
        }
        podNode.addChild(flameNode)

        // The fitted shop parts ride on the pod: the faint rim of the top
        // energy-shielded hull sits behind the pod art, while the plating and
        // the drill tip are drawn over it in the pod art's own grid.
        hullRimNode.texture = PixelArtFactory.glow()
        hullRimNode.size = CGSize(width: 54, height: 54)
        hullRimNode.color = UIColor(red: 0.7, green: 0.92, blue: 1, alpha: 1)
        hullRimNode.colorBlendFactor = 1
        hullRimNode.blendMode = .add
        hullRimNode.alpha = 0.28
        hullRimNode.position = CGPoint(x: podArtHasFlame ? 0.3 : 0, y: -5.3)
        hullRimNode.zPosition = -2
        hullRimNode.isHidden = true
        podNode.addChild(hullRimNode)
        // The fitted parts are drawn on the art's own 70-pixel grid, so they
        // shift with the art's centred anchor.
        let partShift: CGFloat = podArtHasFlame ? -44 * (45.0 / 70.0 - 0.5) : 0
        for part in [hullPlateNode, drillTipNode] {
            part.size = CGSize(width: 44, height: 44)
            part.position = CGPoint(x: partShift, y: 0)
            part.zPosition = 1
            part.isHidden = true
            podNode.addChild(part)
        }
        drillTipNode.zPosition = 2
        setPodAnimation(.flying)
    }

    /// Which animation the pod sprite plays: flying with its rotor spinning,
    /// cutting down through the ground, or the original's blade and drill
    /// transitions as it rests at the surface and starts to dig.
    private enum PodAnimation: Equatable {
        case flying, drilling, opening, ground, closing, drillOut
    }

    private var podAnimation: PodAnimation?
    /// True when the bundled pod frames are in use in place of the procedural pod.
    private var podArtHasFlame = false
    /// True when the flame is a bundled thruster strip rather than the glow.
    private var flameUsesArt = false
    private var podBreaking = false
    /// The angle the pod sprite has turned to, in radians.
    private var podFacing: CGFloat = 0

    /// A teleporter warp in progress: the pod's controls are locked while
    /// the original's frames beam it up, move it, and bring it back down.
    private var warpRunning = false
    private var warpRisky = false
    private var warpTime: Double = 0
    private var warpArrived = false

    /// The original's teleporter clips run their frames at thirty a second:
    /// the pod is moved halfway through and its controls come back at the end.
    private enum WarpClip {
        static let frameTime: Double = 1.0 / 30.0
    }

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
        case .closing:
            // The blades fold back in before the drill comes out to cut.
            podNode.run(SKAction.sequence([
                SKAction.animate(with: PixelArtFactory.closingFrames(),
                                 timePerFrame: 1.0 / 30.0, resize: false, restore: false),
                SKAction.animate(with: PixelArtFactory.drillOutFrames(),
                                 timePerFrame: 0.05, resize: false, restore: false),
                SKAction.repeatForever(SKAction.animate(with: PixelArtFactory.drillFrames(),
                                                         timePerFrame: 0.06,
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

    /// A clear landing spot on the ground beside the save probe: the nearest
    /// surface column to it whose ground tile is still solid, so a pod brought
    /// home after a breach does not come down over the shaft it dug and fall
    /// straight back in.
    private var homeLanding: CGPoint {
        let ground = World.yTop(forRow: World.surfaceRow)
        let centre = World.col(forX: saveDevicePark.x)
        for offset in 0..<World.cols {
            for col in [centre - offset, centre + offset]
            where col >= 0 && col < World.cols {
                if world.isSolid(col: col, row: World.surfaceRow) {
                    return CGPoint(x: (CGFloat(col) + 0.5) * tile, y: ground + tile * 2)
                }
            }
        }
        return surfaceSpawn
    }

    private var isAtSurface: Bool {
        podNode.position.y > World.yTop(forRow: World.surfaceRow)
    }

    private var chamberTop: CGFloat { -CGFloat(Boss.chamberRow) * tile }
    private var chamberBottom: CGFloat { -CGFloat(Boss.chamberRow + Boss.chamberHeightRows) * tile }

    private func placePodAtSurface() {
        cancelFuse()
        pendingGas.removeAll()
        clearDrillTarget()
        saveFlashTime = 0
        saveChimeDelay = 0
        podNode.position = homeLanding
        velocity = .zero
        grounded = false
        cameraNode.position = podNode.position
        autosaveDirty = true
        suppressSurfaceChime = true
    }

    /// The live mine's seed and every tile cleared so far, so a save taken
    /// mid-dive from the options card or as the app backgrounds keeps the
    /// tunnels exactly as they are, with dug ore, burst gas and lava still gone.
    var liveWorldState: (seed: UInt64, mined: [Int]) {
        (world.seed, world.minedList)
    }

    private func rebuildWorld() {
        for node in tileNodes.values {
            node.removeFromParent()
        }
        tileNodes.removeAll()
        removeBoss()
        warpRunning = false
        world = MineWorld(seed: MineWorld.newSeed(), mined: [])
        model.storeWorld(seed: world.seed, mined: [])
        placePodAtSurface()
        autosaveDirty = false
    }

    /// Swaps the scene's mine over to the mine of the save file just loaded
    /// from the title screen: its seed and every cleared tile come back, with
    /// the pod set down on the surface above them.
    private func loadWorld(seed: UInt64, mined: [Int]) {
        for node in tileNodes.values {
            node.removeFromParent()
        }
        tileNodes.removeAll()
        removeBoss()
        warpRunning = false
        let restored = seed == 0 ? MineWorld.newSeed() : seed
        world = MineWorld(seed: restored, mined: mined)
        if restored != seed {
            model.storeWorld(seed: restored, mined: mined)
        }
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
        updateSaveDevice(dt)

        let running = model.isRunLive
        if running {
            stepPhysics(dt)
            updateFuse(dt)
            updateGasChain(dt)
            updateOreGlints(dt)
            updateLavaTicks(dt)
            updateGasSeeps(dt)
            updateGasHisses(dt)
            updateCaveDrips(dt)
            updateNightWind(dt)
            updateCrickets(dt)
            updateHullCreaks(dt)
            updateEarthquakes(dt)
            updateLavaShimmer(dt)
            updateLavaEmbers(dt)
            updateBoss(dt)
            updateTelemetry(dt)
        } else {
            if model.showingMenu || model.showingGameOver || model.showingVictory
                || model.podBreaking {
                pendingGas.removeAll()
                cancelFuse()
            }
            model.input.direction = .zero
            stopLoops()
        }
        updateBossWake()
        updateLampGlow(dt)
        updateLavaGlow(dt)
        updateDustMotes(dt)
        updateDepthVignette()
        updateDamageRim(dt)
        if nanobotSwarm.parent != nil && !canShowNanobots {
            nanobotSwarm.removeFromParent()
            nanobotSwarm.removeAllChildren()
        }
        updatePodShadow()
        updatePodUpgrades()
        updateDrillHint(dt)
        updateBossBar()

        refreshTiles()
        updateCamera(dt)
        updateSky(dt)
        updateLightning(dt)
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

        // Small stars scattered over the sky above the horizon: hidden by
        // day and faded in as the sun sets.
        var seed: UInt64 = 0x5EED_57A2_5EED_57A2
        let starWidth = World.widthPoints + 360
        let starHeight: CGFloat = 1200
        for index in 0..<150 {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let fx = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let fy = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let pick = CGFloat((seed >> 33) & 0xFFFF) / CGFloat(0xFFFF)

            let side: CGFloat = pick > 0.9 ? 3.2 : (pick > 0.55 ? 2.0 : 1.2)
            let star = SKSpriteNode(texture: PixelArtFactory.star(),
                                     size: CGSize(width: side, height: side))
            star.alpha = 0.4 + 0.6 * pick
            if pick > 0.85 {
                star.color = UIColor(red: 1, green: 0.94, blue: 0.78, alpha: 1)
            } else if pick > 0.45 {
                star.color = UIColor(red: 0.88, green: 0.92, blue: 1, alpha: 1)
            } else {
                star.color = UIColor(red: 0.7, green: 0.78, blue: 0.98, alpha: 1)
            }
            star.colorBlendFactor = 1
            star.position = CGPoint(x: -180 + fx * starWidth,
                                     y: horizon + 24 + fy * (starHeight - 24))
            starsNode.addChild(star)
            // A few of the stars twinkle at night, each at its own uneven pace.
            if index % 10 == 0 {
                twinkleStars.append((node: star,
                                     base: star.alpha,
                                     phase: Double.random(in: 0..<(2 * Double.pi)),
                                     speed: Double.random(in: 0.7...1.5)))
            }
        }
        starsNode.zPosition = -18.5
        starsNode.alpha = 0
        starsNode.isHidden = true
        worldNode.addChild(starsNode)

        // The warm band along the horizon behind the buildings: lit through
        // the dawn and dusk turns and hidden through the day and the night.
        horizonGlowNode.texture = PixelArtFactory.horizonWarmth()
        horizonGlowNode.size = CGSize(width: World.widthPoints + 800, height: 260)
        horizonGlowNode.anchorPoint = CGPoint(x: 0.5, y: 0)
        horizonGlowNode.position = CGPoint(x: World.widthPoints / 2, y: horizon)
        horizonGlowNode.zPosition = -18.7
        horizonGlowNode.alpha = 0
        horizonGlowNode.isHidden = true
        worldNode.addChild(horizonGlowNode)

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

        // The dark vignette over the far rock deep in the mine sits above the
        // world and below the night shade, so the HUD stays clear above it.
        depthVignetteNode.texture = PixelArtFactory.vignette()
        depthVignetteNode.size = CGSize(width: size.width * 2, height: size.height * 2)
        depthVignetteNode.zPosition = 39.5
        depthVignetteNode.alpha = 0
        depthVignetteNode.isHidden = true
        cameraNode.addChild(depthVignetteNode)

        // The red hit rim sits over the world and the night shade, below the
        // lightning sheet and the HUD, and never darkens the pod in the middle.
        damageRimNode.texture = PixelArtFactory.hitRim()
        damageRimNode.size = CGSize(width: size.width * 2, height: size.height * 2)
        damageRimNode.zPosition = 40.2
        damageRimNode.alpha = 0
        damageRimNode.isHidden = true
        cameraNode.addChild(damageRimNode)

        // The lightning sheet covers the whole view: pale and additive, so it
        // brightens the night sky and the town alike as it flashes on.
        lightningFlashNode.color = UIColor(red: 0.86, green: 0.9, blue: 1, alpha: 1)
        lightningFlashNode.size = CGSize(width: size.width * 2, height: size.height * 2)
        lightningFlashNode.blendMode = .add
        lightningFlashNode.zPosition = 40.5
        lightningFlashNode.alpha = 0
        lightningFlashNode.isHidden = true
        cameraNode.addChild(lightningFlashNode)
    }

    /// The sun arcs from off the left edge to off the right edge over the
    /// surface; the moon takes its place at night and the light fades down and
    /// back up through the day.
    private func updateSky(_ dt: Double) {
        // The days, the twinkling stars and the shop glows only move while
        // the run is live; a menu or overlay holds them where they are.
        let live = model.isRunLive
        if live {
            dayTime = (dayTime + dt).truncatingRemainder(dividingBy: Sky.dayLength)
        }
        let cycle = dayTime / Sky.dayLength
        let horizon = World.yTop(forRow: World.surfaceRow)
        let travel = World.widthPoints + 260
        let rise: CGFloat = 470

        let night = nightAmount(cycle)
        nightShade.alpha = night * 0.38
        skyNode.color = UIColor(red: 0.30, green: 0.34, blue: 0.55, alpha: 1)
        skyNode.colorBlendFactor = night * 0.85
        // The stars fade in as the sun sets and out as it rises again.
        starsNode.alpha = night
        starsNode.isHidden = night <= 0
        // A few stars twinkle gently with uneven timing while the night sky
        // shows, settling back to steady points as dawn comes.
        if live {
            twinkleTime += dt
        }
        if night > 0.001 {
            for star in twinkleStars {
                let wave = CGFloat(0.5 + 0.5 * sin(twinkleTime * star.speed + star.phase))
                star.node.alpha = star.base * (1 - 0.65 * night * wave)
            }
        } else {
            for star in twinkleStars where star.node.alpha != star.base {
                star.node.alpha = star.base
            }
        }
        // The warm horizon glows as the sun crosses the horizon at its rise
        // and its set, fading out into the day and the night.
        let warmth = dawnDuskAmount(cycle)
        horizonGlowNode.alpha = warmth
        horizonGlowNode.isHidden = warmth <= 0.001
        // The shop windows and signs light up as night falls and go dark
        // again at dawn. The building the pod pulls up to at night brightens
        // above the rest and settles back as it moves away.
        let focus = focusedShop()
        for group in shopGlows {
            let current = shopFocus[group.kind] ?? 0
            if live {
                let target: CGFloat = group.kind == focus ? 1 : 0
                let step = CGFloat(dt) * 2.5
                let next = current + max(-step, min(step, target - current))
                shopFocus[group.kind] = next
            }
            let shown = shopFocus[group.kind] ?? 0
            let alpha = night * (0.55 + 0.45 * shown)
            for glow in group.nodes {
                glow.alpha = alpha
            }
        }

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
        // The pod lands beside the save device: it does not save until the
        // pod has left it and come back.
        saveDeviceReady = false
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
                // The ship drives off to the right and is gone for the run.
                ship.position = CGPoint(x: World.widthPoints + ship.size.width, y: shipPark.y)
                ship.isHidden = true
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
                ship.position = CGPoint(x: World.widthPoints + ship.size.width, y: shipPark.y)
                ship.isHidden = true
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
            setPodPartsHidden(true)
            podNode.removeAction(forKey: "pod")
            podNode.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                                 timePerFrame: 0.05,
                                                                 resize: false,
                                                                 restore: false)),
                        withKey: "pod")
        } else {
            setPodPartsHidden(false)
            podAnimation = nil
            setPodAnimation(.flying)
        }
    }

    // MARK: - Fitted upgrades

    /// Dresses the pod in the parts fitted at the Upgrade Shop: the drill tip
    /// in the metal of the fitted drill, the heavier plating and shield rim of
    /// the fitted hull, and the engine flame the fitted engine burns. It runs
    /// every frame, so a part bought at the shop shows at once and a loaded
    /// save or a new pod comes out dressed as it was.
    private func updatePodUpgrades() {
        let drillTier = model.tier(.drill)
        let hullTier = model.tier(.hull)
        let engineTier = model.tier(.engine)
        guard drillTier != shownDrillTier || hullTier != shownHullTier
            || engineTier != shownEngineTier else { return }
        if drillTier != shownDrillTier {
            shownDrillTier = drillTier
            if drillTier > 0 {
                drillTipNode.texture = PixelArtFactory.podDrillTip(tier: drillTier)
            }
        }
        if hullTier != shownHullTier {
            shownHullTier = hullTier
            if hullTier > 0 {
                hullPlateNode.texture = PixelArtFactory.podPlating(tier: hullTier)
            }
        }
        if engineTier != shownEngineTier {
            shownEngineTier = engineTier
            dressPodEngine(engineTier)
        }
        refreshPodParts()
    }

    /// The engine's flame sits dim and orange on the stock engine, then grows
    /// brighter and shifts toward blue as the engine climbs its tiers.
    private func dressPodEngine(_ tier: Int) {
        let top = CGFloat(max(1, UpgradeCategory.engine.maxTier))
        let climb = min(1, max(0, CGFloat(tier) / top))
        if !flameUsesArt {
            let color = UIColor(red: 1.0 + (0.35 - 1.0) * climb,
                                green: 0.6 + (0.68 - 0.6) * climb,
                                blue: 0.2 + (1.0 - 0.2) * climb,
                                alpha: 1)
            let side = 14 + 12 * climb
            flameNode.color = color
            flameNode.colorBlendFactor = 1
            flameNode.size = CGSize(width: side, height: side)
        }
        flameNode.alpha = 0.35 + 0.55 * climb
    }

    /// Shows the fitted parts the current tiers call for, unless the pod is
    /// playing the original's own break-up or teleporter frames.
    private func refreshPodParts() {
        drillTipNode.isHidden = podPartsHidden || shownDrillTier <= 0
        hullPlateNode.isHidden = podPartsHidden || shownHullTier <= 0
        hullRimNode.isHidden = podPartsHidden
            || shownHullTier < UpgradeCategory.hull.maxTier
    }

    /// Steps the fitted parts out of the way while the pod plays its own clips.
    private func setPodPartsHidden(_ hidden: Bool) {
        guard hidden != podPartsHidden else { return }
        podPartsHidden = hidden
        refreshPodParts()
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

    /// How warm the horizon glows as the sun rises and sets: 0 through the
    /// day and the night, rising to 1 as the sun crosses the horizon.
    private func dawnDuskAmount(_ cycle: Double) -> CGFloat {
        let edge: Double = 0.06
        // The sun comes up at the start of the day and goes down at its end.
        let rise = min(cycle, 1 - cycle)
        let set = abs(cycle - Sky.daylight)
        let near = min(rise, set)
        guard near < edge else { return 0 }
        let t = CGFloat(1 - near / edge)
        return t * t * (3 - 2 * t)
    }

    private func processCommands() {
        let live = model.isRunLive
        for action in model.input.drain() {
            switch action {
            case .dynamite:
                if live, fuseTime <= 0, model.useConsumable(.dynamite) {
                    lightFuse(radius: 1.6, selfDamage: 6, bossDamage: 40)
                }
            case .plasticExplosive:
                if live, fuseTime <= 0, model.useConsumable(.plasticExplosive) {
                    lightFuse(radius: 2.6, selfDamage: 12, bossDamage: 80)
                }
            case .reserveFuel:
                if live, model.useConsumable(.reserveFuel) {
                    // The original's reserve tank pours 25 litres into the tank.
                    model.addFuel(25)
                    AudioEngine.shared.play(.refuel)
                }
            case .hullRepair:
                if live, model.useConsumable(.hullRepair) {
                    // The nanobots patch 30 points of hull.
                    let previousHull = model.hull
                    model.heal(30)
                    AudioEngine.shared.play(.repair)
                    if model.hull > previousHull && canShowNanobots {
                        swarmNanobots()
                    }
                }
            case .teleporter:
                if live, !warpRunning, model.useConsumable(.teleporter) {
                    startWarp(risky: false)
                }
            case .quantumTeleporter:
                if live, !warpRunning, model.useConsumable(.quantumTeleporter) {
                    startWarp(risky: true)
                }
            case .respawn:
                placePodAtSurface()
            case .newGame:
                rebuildWorld()
                startIntro()
            case .loadWorld(let seed, let mined):
                loadWorld(seed: seed, mined: mined)
                model.worldDidLoad()
            case .bonus(let amount):
                bonusPopup(amount)
            }
        }
    }

    private var canShowNanobots: Bool {
        model.isRunLive && !isAtSurface && !warpRunning
    }

    /// Orbit the hull in pod-local coordinates, then leave a few glints on
    /// the plating as the bundled repair sound trails off.
    private func swarmNanobots() {
        nanobotSwarm.removeAllActions()
        nanobotSwarm.removeAllChildren()
        nanobotSwarm.position = hullRimNode.position
        nanobotSwarm.zPosition = 3
        if nanobotSwarm.parent == nil { podNode.addChild(nanobotSwarm) }

        let duration = 2.7
        let count = 14
        for i in 0..<count {
            let side: CGFloat = i.isMultiple(of: 3) ? 5 : 3
            let spark = SKSpriteNode(texture: PixelArtFactory.star(),
                                     size: CGSize(width: side, height: side))
            spark.color = UIColor(red: 0.2, green: 1, blue: 0.45, alpha: 1)
            spark.colorBlendFactor = 1
            spark.blendMode = .add
            spark.alpha = 0
            nanobotSwarm.addChild(spark)

            let phase = Double(i) * 2 * .pi / Double(count)
            let orbit = Double.random(in: 19...24)
            let contact = Double.random(in: 6...12)
            let turn = Double.random(in: 6...9)
            spark.run(.customAction(withDuration: duration) { [weak self] node, elapsed in
                guard let self else { return }
                let t = Double(elapsed)
                let inward = self.smoothStep((t - 0.14) / 0.75)
                let radius = orbit + (contact - orbit) * inward
                let angle = phase + turn * (1 - exp(-2.6 * t)) + t
                node.position = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius * 0.85)
                let twinkle = 0.76 + 0.24 * sin(phase + t * 21)
                let fade = self.smoothStep(t / 0.07) * (1 - self.smoothStep((t - 0.85) / (duration - 0.85)))
                node.alpha = CGFloat(twinkle * fade)
            })
        }
        nanobotSwarm.run(.sequence([
            .wait(forDuration: duration),
            .run { [weak self] in
                self?.nanobotSwarm.removeAllChildren()
                self?.nanobotSwarm.removeFromParent()
            },
        ]))
    }

    /// Mr. Natas's bonus rises from the pod as the original's popup does:
    /// the yellow text pops out above the machine, lifts off and fades.
    private func bonusPopup(_ amount: Int) {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "Bonus\n+$\(amount.formatted())"
        label.numberOfLines = 2
        label.fontSize = 14
        label.fontColor = .yellow
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .bottom
        label.position = CGPoint(x: podNode.position.x, y: podNode.position.y + 26)
        label.zPosition = 40
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 44, duration: 1.3)
        let fade = SKAction.fadeOut(withDuration: 1.3)
        label.run(SKAction.sequence([SKAction.group([rise, fade]),
                                     SKAction.removeFromParent()]))
        spawnBurst(at: podNode.position, color: .yellow, count: 6, speed: 70)
    }

    // MARK: - Pod physics

    private func stepPhysics(_ dt: Double) {
        // While a teleporter beams the pod up its controls are locked and the
        // warp's own frames carry it to the surface.
        if warpRunning {
            warpStep(dt)
            return
        }

        let input = model.input.direction
        let step = CGFloat(dt)
        // A deliberate sideways push into rock cuts it instead of lifting the
        // pod: sideways intent wins over the thrust while a tile is in reach.
        var cuttingSide = false
        if model.fuel > 0.01, let side = sideCutDirection(input), alignedForSideCut(),
           overSolidGround() {
            cuttingSide = world.isDrillable(col: World.col(forX: podNode.position.x + side * tile),
                                            row: World.row(forY: podNode.position.y))
        }
        let thrusting = input.dy > 0.25 && model.fuel > 0.01 && !cuttingSide
        let atSurface = isAtSurface

        // Holding down while standing on rock locks the pod over the tile it
        // is cutting, so drilling lines up instead of sliding the pod away.
        let aligned = alignForDrilling(input)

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
        if model.fuel > 0.01, let target = activeTarget() ?? drillCandidate(input) {
            let index = MineWorld.index(col: target.col, row: target.row)
            if target.dir.dx > 0 {
                facing = .pi / 2
            } else if target.dir.dx < 0 {
                facing = -.pi / 2
            } else {
                facing = 0
            }
            if let aligned { podNode.position = aligned }
            if drillTarget == nil {
                drillTarget = index
                drillStart = podNode.position
                drillDir = target.dir
                digTime = 0
            }
            // The original dig speed is the drill tier in tiles per second,
            // slowed with depth by its depth modifier.
            let depthFraction = min(1, max(0, model.depth / 10_000))
            let depthModifier = 0.1 + 0.9 * (1 - depthFraction)
            let breakTime = max(0.05, 1 / (0.4 * model.drillPower * depthModifier))
            drillProgress += dt / breakTime
            // The original's pod works its way through the tile it is cutting:
            // the drill rocks it in and out while it drifts deeper into the hole,
            // down or sideways, and it rests in the hole the tile leaves.
            digTime += dt
            let rock = CGFloat(sin(digTime * 2 * .pi * 7.5)) * 1.4
            let axis = drillDir
            let centre = tileCenter(col: target.col, row: target.row)
            let progress = CGFloat(min(1, drillProgress))
            var position = podNode.position
            // The pod comes to rest in the centre of the hole it makes, never
            // past it into the block beyond, so it can always fly away after.
            if axis.dx != 0 {
                let reach = min(tile * 1.2, max(0, (centre.x - drillStart.x) * axis.dx))
                position.x = drillStart.x + axis.dx * (reach * progress + rock)
            } else {
                let reach = min(tile * 1.2, max(0, (centre.y - drillStart.y) * axis.dy))
                position.y = drillStart.y + axis.dy * (reach * progress + rock)
            }
            podNode.position = position
            if drillProgress >= 0.5 {
                // Halfway through, the original swaps in the partially dug sprite.
                let cut: PixelArtFactory.Cut = axis.dy < 0 ? .down : (axis.dx < 0 ? .left : .right)
                let dug = PixelArtFactory.halfway(cut)
                if let node = tileNodes[index], node.texture !== dug {
                    node.texture = dug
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
                breakTile(col: target.col, row: target.row)
            }
        } else {
            if let aligned { podNode.position = aligned }
            clearDrillTarget()
        }
        updateBoulderBlock(input, drilling: drilling)

        podFacing += (facing - podFacing) * min(1, step * 10)
        podNode.zRotation = podFacing
        // Which way the pod's nose is turned, for the puff when it turns round.
        let heading: CGFloat = drilling ? drillDir.dx : (abs(input.dx) > 0.2 ? input.dx : 0)

        // Movement against the grid.
        let (moved, landing) = sweep(podNode.position,
                                     dx: velocity.dx * step,
                                     dy: velocity.dy * step)
        podNode.position = moved
        grounded = collides(CGPoint(x: moved.x, y: moved.y - 1.5))

        if landing > Tuning.fallDamageSpeed {
            // A hard landing costs half the fall speed, counted in tiles a second.
            hurtHull(Double(landing / tile) * 0.5)
            spawnBurst(at: CGPoint(x: moved.x, y: moved.y - Tuning.podHalfHeight),
                       color: UIColor(red: 0.6, green: 0.45, blue: 0.3, alpha: 1), count: 8, speed: 120)
            AudioEngine.shared.play(.land)
        }
        // Touching down on the rock kicks up a ring of brown dust under the
        // pod, bigger for a harder landing.
        if landing > 60 {
            landingDust(at: CGPoint(x: moved.x, y: moved.y - Tuning.podHalfHeight),
                        speed: landing)
        }

        flameNode.isHidden = !thrusting
        updateExhaust(dt: dt, thrusting: thrusting, drilling: drilling, heading: heading)
        setDrillLoop(drilling)
        setThrustLoop(thrusting)
        if drilling {
            // With its blades out, the pod closes them first; then the drill
            // comes out once and keeps cutting.
            if podAnimation != .drilling, podAnimation != .drillOut, podAnimation != .closing {
                if podAnimation == .flying || podAnimation == .opening || podAnimation == .ground {
                    setPodAnimation(.closing)
                } else {
                    setPodAnimation(.drillOut)
                }
            }
        } else if thrusting || !atSurface {
            setPodAnimation(.flying)
        } else if podAnimation == nil || podAnimation == .flying
                    || podAnimation == .drilling || podAnimation == .drillOut
                    || podAnimation == .closing {
            // Coming to rest at the surface (or a shop) opens the blades.
            setPodAnimation(.opening)
        }

        if model.lowOnFuel(depth: World.feet(forY: podNode.position.y),
                           atSurface: atSurface) {
            lowFuelTimer -= dt
            if lowFuelTimer <= 0 {
                lowFuelTimer = 1.4
                AudioEngine.shared.play(.lowFuel, volume: 0.5)
            }
        } else {
            lowFuelTimer = 0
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

    /// The tile the pod is already cutting. Once the drill bites, the pod sees
    /// that tile through to the end even if the stick is let go, so it never
    /// stops halfway into the rock.
    private func activeTarget() -> (col: Int, row: Int, dir: CGVector)? {
        guard let index = drillTarget else { return nil }
        return (col: index % World.cols, row: index / World.cols, dir: drillDir)
    }

    /// The direction the stick is deliberately pushing sideways into rock:
    /// +1 right, -1 left, or nil while the push is gentle enough to just fly
    /// or steep enough that digging down takes priority. The touch stick reads
    /// the same thresholds to turn amber while the drill will bite.
    private func sideCutDirection(_ input: CGVector) -> CGFloat? {
        guard abs(input.dx) >= Tuning.sideDrillPush,
              abs(input.dy) < Tuning.sideDrillLevel,
              input.dy >= -Tuning.sideDrillDown else { return nil }
        return input.dx > 0 ? 1 : -1
    }

    /// True when the pod sits level with the middle of the row it is in: a
    /// sideways push then meets a flat wall face straight on instead of
    /// biting an uneven ledge the pod happens to be flying past.
    private func alignedForSideCut() -> Bool {
        let row = World.row(forY: podNode.position.y)
        let centreY = -CGFloat(row) * tile - tile / 2
        return abs(podNode.position.y - centreY) <= Tuning.sideDrillAlign
    }

    /// True when solid ground lies directly beneath the row the pod is in: a
    /// pod hovering over an opening cannot drill sideways into the wall beside
    /// the hole until it is down at ground level.
    private func overSolidGround() -> Bool {
        let col = World.col(forX: podNode.position.x)
        let row = World.row(forY: podNode.position.y)
        return world.isSolid(col: col, row: row + 1)
    }

    /// Shows the warm outline over the tile the drill is about to bite: the
    /// tile already being cut, or the rock the stick is pushing the pod into.
    /// It pulses gently and stays hidden under overlays, during the intro and
    /// warp, and on an empty tank.
    private func updateDrillHint(_ dt: Double) {
        guard let hint = drillHintNode,
              model.isRunLive, !warpRunning,
              model.fuel > 0.01,
              let target = activeTarget() ?? drillCandidate(model.input.direction) else {
            drillHintNode?.isHidden = true
            drillHintTime = 0
            return
        }
        hint.position = tileCenter(col: target.col, row: target.row)
        hint.isHidden = false
        drillHintTime += dt
        hint.alpha = 0.72 + 0.28 * CGFloat(sin(drillHintTime * 5.2))
    }

    /// True when the stick is asking for a cut straight down. At the surface
    /// the pod only digs down on a deliberate, steep downward push, so moving
    /// left and right along the ground does not dig; in the mine the usual
    /// downward push still cuts.
    private func wantsDownDrill(_ input: CGVector) -> Bool {
        if isAtSurface {
            return input.dy < -Tuning.surfaceDrillDown
                && input.dy < -abs(input.dx) * Tuning.surfaceDrillSlope
        }
        return input.dy < -0.35
    }

    /// The drillable tile the pod is pushing into, and the way it cuts it.
    /// Sideways and downward only; never upward.
    private func drillCandidate(_ input: CGVector) -> (col: Int, row: Int, dir: CGVector)? {
        let position = podNode.position
        var candidates: [(col: Int, row: Int, dir: CGVector)] = []

        // Sideways: only along the row the pod's centre is in, only while
        // pushing level and hard enough, and only when lined up with a flat
        // face over solid ground, so gentle nudges just fly the pod.
        if let side = sideCutDirection(input), alignedForSideCut(), overSolidGround() {
            let col = World.col(forX: position.x + side * tile)
            candidates.append((col: col, row: World.row(forY: position.y),
                               dir: CGVector(dx: side, dy: 0)))
        }
        // Downward: only straight into the ground under the pod's centre, so
        // an opening beneath the pod lets it drop instead of latching onto the
        // rock at the edge of the hole.
        if wantsDownDrill(input) {
            let row = World.row(forY: position.y - tile)
            candidates.append((col: World.col(forX: position.x), row: row,
                               dir: CGVector(dx: 0, dy: -1)))
        }
        return candidates.first { world.isDrillable(col: $0.col, row: $0.row) }
    }

    /// The drill meeting a solid boulder it cannot cut: when the pod pushes
    /// into one with nothing drillable in the way, its soft low metallic thud
    /// plays once per blocked attempt, before any rock gives way. The step
    /// only runs while the mine is live, so it stays quiet under overlays.
    private func updateBoulderBlock(_ input: CGVector, drilling: Bool) {
        let blocked = !drilling && model.fuel > 0.01 && boulderBlocksDrill(input)
        if blocked && !boulderBlocked {
            AudioEngine.shared.play(.boulderThud, volume: 0.55)
        }
        boulderBlocked = blocked
    }

    /// True when a tile the drill is pushing into is a solid boulder.
    private func boulderBlocksDrill(_ input: CGVector) -> Bool {
        let position = podNode.position
        var candidates: [(col: Int, row: Int)] = []

        if let side = sideCutDirection(input), alignedForSideCut(), overSolidGround() {
            let col = World.col(forX: position.x + side * tile)
            candidates.append((col: col, row: World.row(forY: position.y)))
        }
        if wantsDownDrill(input) {
            let row = World.row(forY: position.y - tile)
            candidates.append((col: World.col(forX: position.x), row: row))
        }
        return candidates.contains { world.kind(col: $0.col, row: $0.row) == .boulder }
    }

    /// Where the pod should sit so its drill is centred on the tile it is cutting.
    /// The pod snaps onto the tile's lane at once so its body sits centred in
    /// the hole it makes instead of overhanging the rock beside it, and the
    /// returned point is used in place of the collision sweep while drilling so
    /// clamping can never shove the pod off its tile.
    private func alignForDrilling(_ input: CGVector) -> CGPoint? {
        // A tile already being cut keeps the pod lined up with it until it
        // breaks, whether the stick is still held or not.
        if let index = drillTarget {
            return alignAxis(to: tileCenter(col: index % World.cols, row: index / World.cols),
                              dir: drillDir)
        }
        // A new tile lines the pod up with the exact tile the drill will bite.
        guard let target = drillCandidate(input) else { return nil }
        return alignAxis(to: tileCenter(col: target.col, row: target.row), dir: target.dir)
    }

    /// Puts the pod on the tile's lane across the axis it is cutting so its
    /// body sits centred in the hole it makes, not over the ground beside it.
    private func alignAxis(to centre: CGPoint, dir: CGVector) -> CGPoint {
        var position = podNode.position
        if dir.dx != 0 {
            position.y = centre.y
        } else {
            position.x = centre.x
        }
        return position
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
        if cell.kind == .gas {
            startGasChain(from: [MineWorld.index(col: col, row: row)])
        }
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
                // The pickup fills the last free space in the cargo bay: the
                // orange CARGO FULL line pops over the pod once per fill.
                if !isAtSurface, model.cargoWeight >= model.cargoCapacity, !cargoFullTold {
                    cargoFullTold = true
                    cargoFullToast()
                }
            }
        } else if cell.kind == .dirt || cell.kind == .hardRock {
            AudioEngine.shared.play(.drillHit, volume: 0.5)
            model.runTap(.clink)
        }

        switch cell.kind {
        case .gas:
            AudioEngine.shared.play(.gasBurst)
            spawnDustBurst(at: center, color: particleColor(for: .gas), count: 16, speed: 160)
            if distanceToPod(center) < tile * 1.6 {
                hurtHull(8)
            }
        case .lava:
            AudioEngine.shared.play(.lavaHiss, volume: 0.6)
            spawnDustBurst(at: center, color: particleColor(for: .lava), count: 16, speed: 150)
            // The original's lava damage: 45 points, cut back by the radiator.
            hurtHull(45 * (1 - model.heatTolerance))
            // The radiator takes the heat back: it hisses softly as it cools
            // the pod, while the stock fan with no guard stays quiet.
            if model.heatTolerance > 0 {
                AudioEngine.shared.play(.radiatorHiss, volume: 0.5)
            }
        default:
            break
        }
    }

    /// Sets off a charge: its fuse spits sparks at the pod for the moment
    /// before the blast goes off, so the charge reads as live before it
    /// detonates. The bigger plastic explosive burns a touch longer.
    private func lightFuse(radius: CGFloat, selfDamage: Double, bossDamage: Double) {
        fuseTime = radius > 2.2 ? 0.65 : 0.5
        fuseRadius = radius
        fuseSelfDamage = selfDamage
        fuseBossDamage = bossDamage
        fuseSparkTimer = 0

        // The fuse's cord and burning tip ride on the pod while it burns.
        let fuse = SKNode()
        fuse.position = CGPoint(x: 0, y: 30)
        fuse.zPosition = 30
        let cord = SKSpriteNode(texture: PixelArtFactory.particle(),
                                 size: CGSize(width: 2, height: 7))
        cord.color = UIColor(red: 0.42, green: 0.32, blue: 0.2, alpha: 1)
        cord.colorBlendFactor = 1
        cord.position = CGPoint(x: 0, y: -2)
        fuse.addChild(cord)
        let tip = SKSpriteNode(texture: PixelArtFactory.glow(),
                                size: CGSize(width: 14, height: 14))
        tip.name = "fuseTip"
        tip.color = UIColor(red: 1, green: 0.78, blue: 0.3, alpha: 1)
        tip.colorBlendFactor = 1
        tip.position = CGPoint(x: 0, y: 2)
        fuse.addChild(tip)
        podNode.addChild(fuse)
        fuseSpark = fuse
    }

    /// Burns the lit fuse: its tip flickers and spits small sparks at the
    /// pod until the moment passes and the blast goes off.
    private func updateFuse(_ dt: Double) {
        guard fuseTime > 0 else { return }
        if model.podBreaking || model.showingGameOver || model.showingVictory
            || model.showingMenu || !model.hasStarted {
            cancelFuse()
            return
        }
        // A shop, radio or other overlay pauses the burning fuse where it is.
        guard model.isRunLive else { return }
        fuseTime -= dt
        guard fuseTime > 0 else {
            let radius = fuseRadius
            let selfDamage = fuseSelfDamage
            let bossDamage = fuseBossDamage
            cancelFuse()
            detonate(radius: radius, selfDamage: selfDamage, bossDamage: bossDamage)
            return
        }

        if let tip = fuseSpark?.childNode(withName: "fuseTip") {
            tip.alpha = CGFloat.random(in: 0.5...1.0)
        }
        fuseSparkTimer -= dt
        guard fuseSparkTimer <= 0 else { return }
        fuseSparkTimer = 0.05
        let origin = podNode.convert(CGPoint(x: 0, y: 32), to: worldNode)
        for _ in 0..<2 {
            let spark = SKSpriteNode(texture: PixelArtFactory.particle(),
                                      size: CGSize(width: 3, height: 3))
            spark.color = Bool.random()
                ? UIColor(red: 1, green: 0.88, blue: 0.4, alpha: 1)
                : UIColor(red: 1, green: 0.64, blue: 0.2, alpha: 1)
            spark.colorBlendFactor = 1
            spark.position = origin
            spark.zPosition = 30
            worldNode.addChild(spark)

            let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
            let reach = CGFloat.random(in: 8...28)
            let fly = SKAction.moveBy(x: cos(angle) * reach,
                                       y: sin(angle) * reach + 8, duration: 0.24)
            let fade = SKAction.fadeOut(withDuration: 0.24)
            spark.run(SKAction.sequence([SKAction.group([fly, fade]),
                                          SKAction.removeFromParent()]))
        }
    }

    /// Puts out the lit fuse: the charge is gone with no blast.
    private func cancelFuse() {
        fuseTime = 0
        fuseSpark?.removeFromParent()
        fuseSpark = nil
    }

    /// Plan one bounded wave per drill hit or charge. Start with every gas
    /// tile the hit cleared, then follow shared edges, nearest pockets first.
    private func startGasChain(from sources: [Int]) {
        guard !sources.isEmpty, model.isRunLive else { return }
        var frontier = sources
        var remaining = 5
        var delay = 0.18
        while !frontier.isEmpty {
            var next: [Int] = []
            for source in frontier {
                for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                    let col = source % World.cols + dx
                    let row = source / World.cols + dy
                    guard world.kind(col: col, row: row) == .gas else { continue }
                    let index = MineWorld.index(col: col, row: row)
                    guard !pendingGas.contains(where: { $0.index == index }) else { continue }
                    pendingGas.append((index, delay + Double(next.count) * 0.035))
                    next.append(index)
                    remaining -= 1
                    if remaining == 0 { return }
                }
            }
            frontier = next
            delay += 0.18
        }
    }

    private func updateGasChain(_ dt: Double) {
        guard !pendingGas.isEmpty, model.isRunLive else { return }
        if model.podBreaking {
            pendingGas.removeAll()
            return
        }
        for i in pendingGas.indices { pendingGas[i].delay -= dt }
        while let i = pendingGas.firstIndex(where: { $0.delay <= 0 }) {
            let index = pendingGas.remove(at: i).index
            let col = index % World.cols
            let row = index / World.cols
            // A later charge or the drill may have reached this pocket first.
            guard world.kind(col: col, row: row) == .gas,
                  var cell = world.clear(col: col, row: row) else { continue }
            if drillTarget == index { clearDrillTarget() }
            // Generated gas has no embedded mineral. Only a chain burst
            // releases a unit of Ironium from an otherwise bare pocket.
            if cell.ore == nil { cell.ore = .ironium }
            handleCleared(cell, col: col, row: row)
            if model.podBreaking {
                pendingGas.removeAll()
                return
            }
        }
    }

    /// Now and then a rare ore near the pod catches the light: a small pale
    /// glint on the gem that fades out, so the rarer finds read as valuable
    /// in the rock. Nothing glints while the pod is above ground.
    private func updateOreGlints(_ dt: Double) {
        oreGlintTimer -= dt
        guard oreGlintTimer <= 0 else { return }
        oreGlintTimer = Double.random(in: 0.55...1.1)
        guard !isAtSurface, let spot = glintSpot() else { return }
        spawnGlint(at: spot)
    }

    /// A tile of rare ore close to the pod that can catch the light, or nil
    /// when there is none in the rock around it.
    private func glintSpot() -> CGPoint? {
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        var spots: [CGPoint] = []
        for row in (podRow - 3)...(podRow + 3) {
            for col in (podCol - 3)...(podCol + 3) {
                guard col >= 0, col < World.cols,
                      row > World.surfaceRow, row < World.rows else { continue }
                guard let ore = world.tile(col: col, row: row).ore,
                      ore.glintsInRock else { continue }
                let centre = tileCenter(col: col, row: row)
                let distance = hypot(centre.x - position.x, centre.y - position.y)
                guard distance > tile * 0.6, distance < tile * 3.4 else { continue }
                spots.append(centre)
            }
        }
        return spots.randomElement()
    }

    /// A small pale glint on a gem that fades out in a moment.
    private func spawnGlint(at point: CGPoint) {
        let glint = SKSpriteNode(texture: PixelArtFactory.star(),
                                  size: CGSize(width: 12, height: 12))
        glint.color = UIColor(red: 1, green: 0.96, blue: 0.82, alpha: 1)
        glint.colorBlendFactor = 1
        glint.alpha = 0
        glint.position = CGPoint(x: point.x + CGFloat.random(in: -6...6),
                                  y: point.y + CGFloat.random(in: -6...6))
        glint.zPosition = 2
        worldNode.addChild(glint)
        let fadeIn = SKAction.fadeAlpha(to: 0.9, duration: 0.05)
        let fadeOut = SKAction.fadeOut(withDuration: 0.3)
        let grow = SKAction.scale(to: 1.35, duration: 0.3)
        glint.run(SKAction.sequence([fadeIn,
                                      SKAction.group([fadeOut, grow]),
                                      SKAction.removeFromParent()]))
    }

    /// An unbroken lava pocket near the pod bubbles softly now and then, so a
    /// hot pocket reads before the drill breaks into it. It stays quiet at
    /// the surface and while a shop or other overlay covers the mine.
    private func updateLavaTicks(_ dt: Double) {
        lavaTickTimer -= dt
        guard lavaTickTimer <= 0 else { return }
        lavaTickTimer = Double.random(in: 0.5...1.1)
        guard !isAtSurface, lavaNearPod() else { return }
        AudioEngine.shared.play(.lavaBubble, volume: 0.4)
    }

    /// Unbroken gas pockets close to the pod give themselves away before the
    /// drill touches them: now and then a small puff of pale gas bubbles up
    /// out of the pocket's edge, drifts a short way and fades. It stays off
    /// at the surface and while a shop or other overlay covers the mine.
    private func updateGasSeeps(_ dt: Double) {
        gasSeepTimer -= dt
        guard gasSeepTimer <= 0 else { return }
        gasSeepTimer = Double.random(in: 0.7...1.6)
        guard !isAtSurface, let spot = gasSpot(within: tile * 3.5) else { return }
        spawnGasSeep(at: spot)
    }

    /// A soft hiss from an unbroken gas pocket right beside the pod, so a
    /// pocket reads by ear before the drill breaks into it.
    private func updateGasHisses(_ dt: Double) {
        gasHissTimer -= dt
        guard gasHissTimer <= 0 else { return }
        gasHissTimer = Double.random(in: 1.4...3.0)
        guard !isAtSurface, gasSpot(within: tile * 2.2) != nil else { return }
        AudioEngine.shared.play(.gasSeep, volume: 0.35)
    }

    /// A tile of unbroken gas close to the pod within that reach, or nil when
    /// no pocket sits near it.
    private func gasSpot(within reach: CGFloat) -> CGPoint? {
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        var spots: [CGPoint] = []
        for row in (podRow - 3)...(podRow + 3) {
            for col in (podCol - 3)...(podCol + 3) {
                guard col >= 0, col < World.cols,
                      row >= 0, row < World.rows else { continue }
                guard world.kind(col: col, row: row) == .gas else { continue }
                let centre = tileCenter(col: col, row: row)
                if hypot(centre.x - position.x, centre.y - position.y) < reach {
                    spots.append(centre)
                }
            }
        }
        return spots.randomElement()
    }

    /// One small puff of pale gas seeping out of a pocket's edge: it wells up
    /// at the rim of the tile, drifts a short way off and fades away.
    private func spawnGasSeep(at point: CGPoint) {
        let puff = SKSpriteNode(texture: PixelArtFactory.smoke(),
                                size: CGSize(width: 13, height: 13))
        puff.color = UIColor(red: 0.72, green: 0.95, blue: 0.74, alpha: 1)
        puff.colorBlendFactor = 0.6
        puff.alpha = 0
        // It slips out at the edge of the pocket rather than its middle.
        let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
        puff.position = CGPoint(x: point.x + cos(angle) * tile * 0.46,
                                y: point.y + sin(angle) * tile * 0.46)
        puff.zPosition = 3
        worldNode.addChild(puff)
        let duration = Double.random(in: 0.8...1.2)
        let drift = SKAction.moveBy(x: CGFloat.random(in: -10...10),
                                    y: CGFloat.random(in: 12...22), duration: duration)
        let grow = SKAction.scale(to: 1.3, duration: duration)
        let fade = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.55, duration: duration * 0.3),
            SKAction.fadeOut(withDuration: duration * 0.7),
        ])
        puff.run(SKAction.sequence([SKAction.group([drift, grow, fade]),
                                    SKAction.removeFromParent()]))
    }

    /// A faint warm shimmer of rising wavy heat rises now and then over an
    /// unbroken lava pocket close to the pod, so a hot pocket reads before
    /// the drill breaks into it. It stays off at the surface and while a shop
    /// or other overlay covers the mine.
    private func updateLavaShimmer(_ dt: Double) {
        shimmerTimer -= dt
        guard shimmerTimer <= 0 else { return }
        shimmerTimer = 0.22
        guard !isAtSurface, let spot = shimmerSpot() else { return }
        spawnShimmer(at: spot)
    }

    /// A point on an unbroken lava tile close to the pod where the heat
    /// shimmer rises, or nil when no lava pocket sits near it.
    private func shimmerSpot() -> CGPoint? {
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        var spots: [CGPoint] = []
        for row in (podRow - 3)...(podRow + 3) {
            for col in (podCol - 3)...(podCol + 3) {
                guard col >= 0, col < World.cols,
                      row >= 0, row < World.rows else { continue }
                guard world.kind(col: col, row: row) == .lava else { continue }
                let centre = tileCenter(col: col, row: row)
                if hypot(centre.x - position.x, centre.y - position.y) < tile * 3.5 {
                    spots.append(centre)
                }
            }
        }
        return spots.randomElement()
    }

    /// One small faint wisp of warm heat: it drifts up wobbling sideways and
    /// fades in and out over the lava tile.
    private func spawnShimmer(at point: CGPoint) {
        let wisp = SKSpriteNode(texture: PixelArtFactory.heatShimmer(),
                                 size: CGSize(width: 10, height: 18))
        wisp.alpha = 0
        wisp.position = CGPoint(x: point.x + CGFloat.random(in: -tile / 2...tile / 2),
                                 y: point.y + CGFloat.random(in: -tile / 3...tile / 3))
        wisp.zPosition = 3
        worldNode.addChild(wisp)
        let rise = SKAction.moveBy(x: 0, y: 26, duration: 0.75)
        let sway = SKAction.sequence([
            SKAction.moveBy(x: 3, y: 0, duration: 0.13),
            SKAction.moveBy(x: -6, y: 0, duration: 0.25),
            SKAction.moveBy(x: 6, y: 0, duration: 0.25),
            SKAction.moveBy(x: -3, y: 0, duration: 0.12),
        ])
        let fade = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.5, duration: 0.18),
            SKAction.fadeOut(withDuration: 0.57),
        ])
        wisp.run(SKAction.sequence([SKAction.group([rise, sway, fade]),
                                     SKAction.removeFromParent()]))
    }

    /// Over unbroken lava pockets close to the pod a few tiny glowing embers
    /// lift slowly and unevenly off the lava and fade away, so a hot pocket
    /// reads at a glance. They stay off at the surface and under overlays.
    private func updateLavaEmbers(_ dt: Double) {
        lavaEmberTimer -= dt
        guard lavaEmberTimer <= 0 else { return }
        lavaEmberTimer = Double.random(in: 0.5...1.3)
        guard !isAtSurface, let spot = shimmerSpot() else { return }
        for _ in 0..<Int.random(in: 1...2) {
            spawnEmber(at: spot)
        }
    }

    /// One tiny glowing ember lifting lazily off a lava tile, drifting a
    /// little as it rises and fading in and out before it goes.
    private func spawnEmber(at point: CGPoint) {
        let side = CGFloat.random(in: 1.8...2.8)
        let ember = SKSpriteNode(texture: PixelArtFactory.particle(),
                                 size: CGSize(width: side, height: side))
        ember.color = UIColor(red: 1, green: 0.62, blue: 0.2, alpha: 1)
        ember.colorBlendFactor = 1
        ember.blendMode = .add
        ember.alpha = 0
        ember.position = CGPoint(x: point.x + CGFloat.random(in: -tile / 2.2...tile / 2.2),
                                 y: point.y + CGFloat.random(in: -tile / 3...tile / 3))
        ember.zPosition = 3
        worldNode.addChild(ember)
        let duration = Double.random(in: 0.7...1.1)
        let rise = SKAction.moveBy(x: 0, y: CGFloat.random(in: 20...34), duration: duration)
        let drift = SKAction.moveBy(x: CGFloat.random(in: -7...7), y: 0, duration: duration)
        let fade = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.85, duration: 0.15),
            SKAction.fadeOut(withDuration: duration - 0.15),
        ])
        ember.run(SKAction.sequence([SKAction.group([rise, drift, fade]),
                                     SKAction.removeFromParent()]))
    }

    /// Deep in the mine, well below the sunlit upper rows, a faint cave drip
    /// falls now and then: sparse soft low plops, quiet at the surface and
    /// while a shop or other overlay covers the mine.
    private func updateCaveDrips(_ dt: Double) {
        caveDripTimer -= dt
        guard caveDripTimer <= 0 else { return }
        caveDripTimer = Double.random(in: 1.8...4.2)
        guard !isAtSurface,
              World.feet(forY: podNode.position.y) > 3_000 else { return }
        AudioEngine.shared.play(.caveDrip, volume: 0.35)
    }

    /// At night on the surface a soft low wind gust sighs now and then, so the
    /// night air reads over the town like the stars do. It stays sparse, is
    /// silent in the daylight and underground, and stops under overlays.
    private func updateNightWind(_ dt: Double) {
        nightWindTimer -= dt
        guard nightWindTimer <= 0 else { return }
        nightWindTimer = Double.random(in: 4.5...9.5)
        guard isAtSurface else { return }
        let night = nightAmount(dayTime / Sky.dayLength)
        guard night > 0.5 else { return }
        AudioEngine.shared.play(.nightWind, volume: Float(0.4 * night))
    }

    /// At night on the surface a soft dry cricket chirps now and then over the
    /// town like the stars and the night wind. It stays sparse, is silent in
    /// the daylight and underground, and stops under overlays.
    private func updateCrickets(_ dt: Double) {
        cricketTimer -= dt
        guard cricketTimer <= 0 else { return }
        cricketTimer = Double.random(in: 2.5...6.5)
        guard isAtSurface else { return }
        let night = nightAmount(dayTime / Sky.dayLength)
        guard night > 0.5 else { return }
        AudioEngine.shared.play(.cricketChirp, volume: Float(0.3 * night))
    }

    /// The hull straining under its low-hull warning gives a short soft low
    /// metallic creak now and then, so a damaged hull reads by ear as well as
    /// on the HUD and the flickering lamp. It stays sparse and stops once the
    /// hull is repaired or the pod is back at the surface.
    private func updateHullCreaks(_ dt: Double) {
        hullCreakTimer -= dt
        guard hullCreakTimer <= 0 else { return }
        hullCreakTimer = Double.random(in: 1.8...3.6)
        guard !isAtSurface, model.hullFraction < 0.25 else { return }
        AudioEngine.shared.play(.hullCreak, volume: 0.5)
    }

    /// Below about 1,500 ft the core's vibrations now and then roll through
    /// the mine as a tremor: a low rumble, a short shake of the camera and a
    /// rain of dust and pebbles from the roof of the tunnel around the pod.
    /// Tremors never bite the hull, and never start at the surface, under an
    /// overlay or during the guardian fight.
    private func updateEarthquakes(_ dt: Double) {
        guard model.isRunLive else { return }
        if quakeTime > 0 {
            quakeTime = max(0, quakeTime - dt)
            quakeDustTimer -= dt
            if quakeDustTimer <= 0 {
                quakeDustTimer = Double.random(in: 0.08...0.2)
                shedQuakeDust()
            }
        }
        quakeTimer -= dt
        guard quakeTimer <= 0 else { return }
        quakeTimer = Double.random(in: 22...48)
        startQuake()
    }

    /// Starts one tremor if the pod is deep enough for the core to shake it.
    private func startQuake() {
        guard model.isRunLive, quakeTime <= 0, !isAtSurface, boss == nil,
              World.feet(forY: podNode.position.y) > Tuning.quakeDepth else { return }
        quakeLength = Double.random(in: 1.4...2.2)
        quakeTime = quakeLength
        quakeDustTimer = 0
        startShake(seconds: quakeLength, strength: 6)
        AudioEngine.shared.play(.quakeRumble, volume: 0.6)
        model.flash("Tremor — hold steady")
        // The first dust and pebbles shake loose at once as it starts.
        for _ in 0..<6 {
            shedQuakeDust()
        }
    }

    /// Drops a puff of dust, and now and then a small pebble, from the roof of
    /// the tunnel above the pod so the tremor reads in the rock around it.
    private func shedQuakeDust() {
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        let col = min(max(podCol + Int.random(in: -4...4), 0), World.cols - 1)
        // Climb the open tunnel to the solid tile that roofs it.
        var roofRow = podRow - 1
        var climb = 0
        while roofRow > 0, climb < 6, !world.kind(col: col, row: roofRow).isSolid {
            roofRow -= 1
            climb += 1
        }
        guard roofRow > 0, world.kind(col: col, row: roofRow).isSolid else { return }
        let roofY = World.yTop(forRow: roofRow) - tile
        let x = (CGFloat(col) + 0.5) * tile + CGFloat.random(in: -tile * 0.35...tile * 0.35)

        let dust = SKSpriteNode(texture: PixelArtFactory.smoke(),
                                size: CGSize(width: 12, height: 12))
        dust.color = UIColor(red: 0.58, green: 0.5, blue: 0.42, alpha: 1)
        dust.colorBlendFactor = 0.6
        dust.alpha = 0.7
        dust.position = CGPoint(x: x, y: roofY)
        dust.zPosition = 18
        worldNode.addChild(dust)
        let fall = SKAction.moveBy(x: CGFloat.random(in: -5...5),
                                   y: -CGFloat.random(in: 22...38), duration: 0.55)
        dust.run(SKAction.sequence([SKAction.group([fall, SKAction.fadeOut(withDuration: 0.55)]),
                                    SKAction.removeFromParent()]))

        // Pebbles come down less often than the dust.
        guard Int.random(in: 0..<3) == 0 else { return }
        let pebble = SKSpriteNode(texture: PixelArtFactory.chunkFrames().randomElement(),
                                  size: CGSize(width: 5, height: 5))
        pebble.position = CGPoint(x: x + CGFloat.random(in: -5...5), y: roofY)
        pebble.zPosition = 29
        worldNode.addChild(pebble)
        let drop = SKAction.moveBy(x: CGFloat.random(in: -6...6),
                                   y: -CGFloat.random(in: 40...70), duration: 0.42)
        pebble.run(SKAction.sequence([SKAction.group([drop, SKAction.fadeOut(withDuration: 0.42)]),
                                      SKAction.removeFromParent()]))
    }

    /// Now and then on a night over the surface, a quick pale sheet of
    /// lightning flashes across the whole sky and fades back, then a soft low
    /// thunder roll follows a moment later. Both stay quiet in the daylight,
    /// underground, during the intro and while an overlay covers the mine.
    private func updateLightning(_ dt: Double) {
        guard model.isRunLive else {
            lightningFlashTime = 0
            thunderDelay = 0
            lightningFlashNode.alpha = 0
            lightningFlashNode.isHidden = true
            return
        }
        let night = nightAmount(dayTime / Sky.dayLength)
        let canStrike = isAtSurface && night > 0.5
        if thunderDelay > 0 {
            thunderDelay -= dt
            if thunderDelay <= 0, canStrike {
                AudioEngine.shared.play(.thunder, volume: 0.45)
            }
        }
        lightningTimer -= dt
        if lightningTimer <= 0 {
            lightningTimer = Double.random(in: 6...14)
            if canStrike, lightningFlashTime <= 0 {
                lightningFlashTime = lightningFlashDuration
                thunderDelay = Double.random(in: 0.6...1.3)
            }
        }
        if lightningFlashTime > 0, canStrike {
            lightningFlashTime -= dt
            let remaining = CGFloat(max(0, lightningFlashTime / lightningFlashDuration))
            // It snaps on at once and fades away over the rest of the moment.
            let attack = min(1, (1 - remaining) * 16)
            lightningFlashNode.alpha = attack * pow(remaining, 1.9) * 0.75
            lightningFlashNode.isHidden = lightningFlashTime <= 0
        } else {
            lightningFlashNode.alpha = 0
            lightningFlashNode.isHidden = true
        }
    }

    /// True when an unbroken lava tile sits close to the pod.
    private func lavaNearPod() -> Bool {
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        for row in (podRow - 3)...(podRow + 3) {
            for col in (podCol - 3)...(podCol + 3) {
                guard col >= 0, col < World.cols,
                      row >= 0, row < World.rows else { continue }
                guard world.kind(col: col, row: row) == .lava else { continue }
                let centre = tileCenter(col: col, row: row)
                if hypot(centre.x - position.x, centre.y - position.y) < tile * 3.5 {
                    return true
                }
            }
        }
        return false
    }

    private func detonate(radius: CGFloat, selfDamage: Double, bossDamage: Double) {
        let center = podNode.position
        let originCol = World.col(forX: center.x)
        let originRow = World.row(forY: center.y)
        let reach = Int(ceil(radius))
        var gasSources: [Int] = []

        for dRow in -reach...reach {
            for dCol in -reach...reach where hypot(CGFloat(dCol), CGFloat(dRow)) <= radius {
                let col = originCol + dCol
                let row = originRow + dRow
                if let cell = world.clear(col: col, row: row) {
                    handleCleared(cell, col: col, row: row)
                    if cell.kind == .gas {
                        gasSources.append(MineWorld.index(col: col, row: row))
                    }
                }
            }
        }
        startGasChain(from: gasSources)

        spawnExplosion(at: center, radius: radius)
        flashBlast(at: center, radius: radius)
        // The blast jolts the camera for a moment, harder for the bigger charge.
        startShake(seconds: radius > 2.2 ? 0.4 : 0.28,
                   strength: radius > 2.2 ? 9 : 5)
        AudioEngine.shared.play(.explosion)
        model.runTap(.blast)
        velocity.dy = max(velocity.dy, 200)
        grounded = false
        hurtHull(selfDamage)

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
            spawnDustBurst(at: point, color: UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1),
                           count: 30, speed: 240)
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

    /// The brief warm flash of light a charge throws over the rock around it:
    /// brightest at the blast and fading out toward the edges in a blink, so
    /// the tunnel lights up before the dust settles. It sits over the tiles
    /// and behind the pod, spreads wider for the bigger charge, and stays
    /// quiet at the surface and while a shop or other overlay covers the mine.
    private func flashBlast(at point: CGPoint, radius: CGFloat) {
        guard model.isRunLive, !isAtSurface else { return }
        let span = radius * tile * 3.4 + tile * 2
        let flash = SKSpriteNode(texture: PixelArtFactory.glow(),
                                 size: CGSize(width: span, height: span))
        flash.color = UIColor(red: 1.0, green: 0.62, blue: 0.24, alpha: 1)
        flash.colorBlendFactor = 1
        flash.blendMode = .add
        flash.alpha = 0
        flash.position = point
        flash.zPosition = 4
        flash.setScale(0.72)
        worldNode.addChild(flash)

        let peak = CGFloat(min(0.9, 0.6 + 0.12 * radius))
        flash.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeAlpha(to: peak, duration: 0.03),
                SKAction.scale(to: 1.0, duration: 0.05),
            ]),
            SKAction.group([
                SKAction.fadeOut(withDuration: 0.22),
                SKAction.scale(to: 1.12, duration: 0.22),
            ]),
            SKAction.removeFromParent(),
        ]))
    }

    /// The original's Matter Transmitter and Quantum Teleporter warps: the
    /// pod is beamed up in the original's frames, moved where it arrives at
    /// the halfway point, and brought back down in the end frames, with its
    /// controls locked until the warp finishes.
    private func startWarp(risky: Bool) {
        clearDrillTarget()
        stopLoops()
        velocity = .zero
        grounded = false
        warpRunning = true
        warpRisky = risky
        warpTime = 0
        warpArrived = false
        flameNode.isHidden = true
        setPodPartsHidden(true)
        podFacing = 0
        podNode.zRotation = 0

        let frames = risky ? PixelArtFactory.riskyTeleportFrames()
                            : PixelArtFactory.safeTeleportFrames()
        podNode.removeAction(forKey: "pod")
        podNode.texture = frames.first ?? PixelArtFactory.pod()
        if frames.count > 1 {
            podNode.run(SKAction.animate(with: frames, timePerFrame: WarpClip.frameTime,
                                          resize: false, restore: false),
                        withKey: "pod")
        }
        spawnBurst(at: podNode.position, color: warpColor, count: 20, speed: 160)
        AudioEngine.shared.play(.transmission, volume: 0.6)
    }

    private var warpColor: UIColor {
        warpRisky ? UIColor(red: 0.68, green: 0.45, blue: 0.98, alpha: 1)
                  : UIColor(red: 0.40, green: 0.80, blue: 0.62, alpha: 1)
    }

    /// Runs the warp's clock: the pod arrives when the frames reach their
    /// peak, then the end frames bring it back down before the controls return.
    private func warpStep(_ dt: Double) {
        warpTime += dt
        let frames = warpRisky ? PixelArtFactory.riskyTeleportFrames()
                                : PixelArtFactory.safeTeleportFrames()
        let half = Double(max(1, frames.count)) * WarpClip.frameTime

        if !warpArrived, warpTime >= half {
            warpArrived = true
            // The pod arrives where the original's teleport puts it.
            if warpRisky {
                let x = CGFloat.random(in: tile...(World.widthPoints - tile))
                podNode.position = CGPoint(x: x, y: surfaceSpawn.y)
                cameraNode.position = podNode.position
                autosaveDirty = true
                model.flash("Quantum teleport: somewhere above the surface")
            } else {
                placePodAtSurface()
                model.flash("Matter transmitter: back on the surface")
            }
            spawnBurst(at: podNode.position, color: warpColor, count: 20, speed: 160)

            // The warp's end runs the frames back down on the pod.
            let tail = Array(frames.reversed())
            podNode.removeAction(forKey: "pod")
            podNode.texture = tail.first ?? PixelArtFactory.pod()
            if tail.count > 1 {
                podNode.run(SKAction.animate(with: tail, timePerFrame: WarpClip.frameTime,
                                              resize: false, restore: false),
                            withKey: "pod")
            }
        }

        if warpArrived, warpTime >= half * 2 {
            warpRunning = false
            setPodPartsHidden(false)
            podAnimation = nil
            setPodAnimation(.flying)
        }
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
        let halfW = size.width / 2 / cameraZoom + tile * 2
        let halfH = size.height / 2 / cameraZoom + tile * 2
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
            let maxCol = Int(ceil(centre + footprint.width / 2)) - 1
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

    /// The original's dust for a pocket or a blast: smoke puffs that drift up
    /// with the colour of the gas or lava, and chips of dirt thrown out of the
    /// rock. The bundled smoke and chip textures are used; the drawn ones
    /// stand in when the bundle has none.
    private func spawnDustBurst(at point: CGPoint, color: UIColor, count: Int, speed: CGFloat) {
        let puffs = PixelArtFactory.smoke()
        let chips = PixelArtFactory.chunkFrames()
        for index in 0..<count {
            let isPuff = index % 3 == 0
            let side: CGFloat = isPuff ? CGFloat.random(in: 12...18) : CGFloat.random(in: 4...7)
            let texture = isPuff ? puffs : (chips.randomElement() ?? puffs)
            let particle = SKSpriteNode(texture: texture, size: CGSize(width: side, height: side))
            if isPuff {
                particle.color = color
                particle.colorBlendFactor = 0.65
            }
            particle.position = CGPoint(x: point.x + CGFloat.random(in: -tile / 2...tile / 2),
                                        y: point.y + CGFloat.random(in: -tile / 2...tile / 2))
            particle.zPosition = 30
            worldNode.addChild(particle)

            let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
            let magnitude = CGFloat.random(in: speed * 0.4...speed)
            let move = SKAction.moveBy(x: cos(angle) * magnitude * 0.35,
                                       y: sin(angle) * magnitude * 0.35,
                                       duration: 0.55)
            let fade = SKAction.fadeOut(withDuration: 0.55)
            let drop = SKAction.moveBy(x: 0, y: isPuff ? 12 : -28, duration: 0.55)
            particle.run(SKAction.sequence([SKAction.group([move, fade, drop]),
                                            SKAction.removeFromParent()]))
        }
    }

    /// Touching down on the rock kicks up a small ring of brown dust puffs
    /// under the pod that drift out and fade within a moment, bigger for a
    /// harder landing. It stays close to the pod, and since the landing step
    /// only runs while the mine is live it stays quiet under overlays.
    private func landingDust(at point: CGPoint, speed: CGFloat) {
        let strength = max(0.3, min(1, speed / Tuning.fallDamageSpeed))
        let count = Int((5 * strength).rounded()) + 3
        let smoke = PixelArtFactory.smoke()
        let dust = UIColor(red: 0.55, green: 0.43, blue: 0.3, alpha: 1)
        for index in 0..<count {
            let side = (9 + 8 * strength) * CGFloat.random(in: 0.85...1.15)
            let puff = SKSpriteNode(texture: smoke, size: CGSize(width: side, height: side))
            puff.color = dust
            puff.colorBlendFactor = 0.65
            puff.alpha = 0.7
            puff.position = point
            puff.zPosition = 18
            worldNode.addChild(puff)

            // Spread the puffs in a low arc to either side of the pod.
            let t = (CGFloat(index) + 0.5) / CGFloat(count)
            let angle = CGFloat.pi * (0.15 + 0.7 * t)
            let reach = (12 + 22 * strength) * CGFloat.random(in: 0.8...1.15)
            let move = SKAction.moveBy(x: cos(angle) * reach,
                                       y: sin(angle) * reach * 0.7 + 6 * strength,
                                       duration: 0.4)
            let fade = SKAction.fadeOut(withDuration: 0.4)
            let grow = SKAction.scale(to: 1.3, duration: 0.4)
            puff.run(SKAction.sequence([SKAction.group([move, fade, grow]),
                                        SKAction.removeFromParent()]))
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

    /// The original's exhaust: while the pod thrusts up, slips sideways or
    /// hovers it blows a steady stream of pale grey smoke puffs out of its
    /// rear, each drifting a short way and fading; a single puff marks a turn
    /// to face the other way, and nothing comes out while it falls or cuts
    /// rock.
    private func updateExhaust(dt: Double, thrusting: Bool, drilling: Bool, heading: CGFloat) {
        // Turning round to face the other way puffs once.
        let side = heading > 0.2 ? 1 : (heading < -0.2 ? -1 : 0)
        if side != 0 {
            if exhaustSide != 0, side != exhaustSide {
                spawnExhaustPuff(intensity: 0.8)
            }
            exhaustSide = side
        }

        guard !drilling else {
            exhaustTimer = 0
            return
        }
        let flyingSideways = !grounded && abs(velocity.dx) > 40
        let falling = !thrusting && velocity.dy < -20
        let hovering = !grounded && !thrusting && !falling && !flyingSideways
            && abs(velocity.dy) < 30
        guard thrusting || flyingSideways || hovering else {
            exhaustTimer = 0
            return
        }
        exhaustTimer -= dt
        guard exhaustTimer <= 0 else { return }
        exhaustTimer = 0.04
        // The puffs are smaller and fainter when the pod only slips sideways
        // or hangs in the air.
        spawnExhaustPuff(intensity: thrusting ? 1 : 0.5, sideways: flyingSideways)
    }

    /// One smokey exhaust puff from the pod's rear: behind it when it slips
    /// sideways, under its thruster when it climbs or hangs. The puffs come
    /// out in a range of sizes so the stream reads as loose smoke.
    private func spawnExhaustPuff(intensity: CGFloat, sideways: Bool = false) {
        let size = (8 + 5 * intensity) * CGFloat.random(in: 0.8...1.6)
        let puff = SKSpriteNode(texture: PixelArtFactory.smoke(),
                                size: CGSize(width: size, height: size))
        puff.color = UIColor(red: 0.85, green: 0.86, blue: 0.88, alpha: 1)
        puff.colorBlendFactor = 0.8
        puff.alpha = min(0.78, (0.38 + 0.4 * intensity) * CGFloat.random(in: 0.85...1.15))
        puff.zPosition = 29

        var origin = CGPoint(x: podNode.position.x + CGFloat.random(in: -3...3),
                             y: podNode.position.y - Tuning.podHalfHeight - 2)
        var drift = CGVector(dx: CGFloat.random(in: -5...5),
                             dy: -CGFloat.random(in: 12...20))
        if sideways, abs(velocity.dx) > 30 {
            let back: CGFloat = velocity.dx > 0 ? -1 : 1
            origin = CGPoint(x: podNode.position.x + back * (Tuning.podHalfWidth + 3),
                             y: podNode.position.y + CGFloat.random(in: -4...4))
            drift = CGVector(dx: back * CGFloat.random(in: 12...20),
                             dy: CGFloat.random(in: -6...2))
        }
        puff.position = origin
        worldNode.addChild(puff)

        let travel = SKAction.moveBy(x: drift.dx, y: drift.dy, duration: 0.32)
        let fade = SKAction.fadeOut(withDuration: 0.32)
        let grow = SKAction.scale(to: 1.35, duration: 0.32)
        puff.run(SKAction.sequence([SKAction.group([travel, fade, grow]),
                                    SKAction.removeFromParent()]))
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

    /// Pops a small yellow NEW DEPTH line over the pod as the run passes the
    /// deepest depth reached before, lifting off and fading out.
    private func depthToast() {
        guard depthToastNode == nil else { return }
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "NEW DEPTH"
        label.fontSize = 10
        label.fontColor = .yellow
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .bottom
        label.position = CGPoint(x: podNode.position.x, y: podNode.position.y + 28)
        label.zPosition = 40
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 34, duration: 0.9)
        let fade = SKAction.fadeOut(withDuration: 0.9)
        label.run(SKAction.sequence([
            SKAction.group([rise, fade]),
            SKAction.removeFromParent(),
            SKAction.run { [weak self] in self?.depthToastNode = nil },
        ]))
        depthToastNode = label
    }

    /// Pops a small orange CARGO FULL line over the pod as a pickup fills the
    /// last free space in the cargo bay, lifting off and fading out.
    private func cargoFullToast() {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "CARGO FULL"
        label.fontSize = 10
        label.fontColor = .orange
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .bottom
        label.position = CGPoint(x: podNode.position.x, y: podNode.position.y + 28)
        label.zPosition = 40
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 34, duration: 0.9)
        let fade = SKAction.fadeOut(withDuration: 0.9)
        label.run(SKAction.sequence([SKAction.group([rise, fade]), SKAction.removeFromParent()]))
    }

    /// Pops a small red HULL LOW line over the pod as the hull falls under
    /// its warning level, lifting off and fading out.
    private func hullLowToast() {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "HULL LOW"
        label.fontSize = 10
        label.fontColor = .red
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .bottom
        label.position = CGPoint(x: podNode.position.x, y: podNode.position.y + 28)
        label.zPosition = 40
        worldNode.addChild(label)
        let rise = SKAction.moveBy(x: 0, y: 34, duration: 0.9)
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

        let halfW = size.width / 2 / cameraZoom
        let halfH = size.height / 2 / cameraZoom
        let minX = halfW
        let maxX = World.widthPoints - halfW
        if maxX >= minX {
            position.x = min(max(position.x, minX), maxX)
        } else {
            position.x = World.widthPoints / 2
        }
        position.y = min(max(position.y, -(World.heightPoints - halfH)), halfH)

        // The blast's jolt decays back to the camera's resting spot; a menu or
        // overlay covering the mine stops it.
        if !model.isRunLive {
            shakeTime = 0
        } else if shakeTime > 0 {
            shakeTime = max(0, shakeTime - dt)
            let decay = CGFloat(shakeTime / max(0.001, shakeLength))
            let jolt = shakeStrength * decay * decay
            position.x += CGFloat.random(in: -jolt...jolt)
            position.y += CGFloat.random(in: -jolt...jolt)
        }
        cameraNode.position = position
    }

    /// Starts a short decaying shake of the camera around the pod's spot.
    private func startShake(seconds: Double, strength: CGFloat) {
        shakeLength = seconds
        shakeTime = seconds
        shakeStrength = strength
    }

    // MARK: - Telemetry and surface

    private func updateTelemetry(_ dt: Double) {
        guard model.isRunLive else { return }
        telemetryTimer -= dt
        guard telemetryTimer <= 0 else { return }
        telemetryTimer = 0.1

        let position = podNode.position
        let atSurface = isAtSurface
        let wasAtSurface = model.isAtSurface
        let depth = World.feet(forY: position.y)
        let passedRecord = model.updateDepth(depth, atSurface: atSurface)
        model.setNearBuilding(nearBuilding(atSurface: atSurface, x: position.x))
        model.checkTransmission(depth: depth)
        // The pod breaks the surface after a dive: the low chime rings once
        // as it comes back up, but not as a run starts or respawns.
        if atSurface, !wasAtSurface {
            if suppressSurfaceChime {
                suppressSurfaceChime = false
            } else {
                AudioEngine.shared.play(.surfaceChime, volume: 0.5)
            }
        } else if !atSurface {
            suppressSurfaceChime = false
        }
        // The run passes the deepest depth reached before: the NEW DEPTH
        // line pops over the pod as the record breaks.
        if passedRecord {
            depthToast()
        }
        // The cargo bay has room again: the next fill pops its line once more.
        if model.cargoWeight < model.cargoCapacity {
            cargoFullTold = false
        }
        // The hull falls under its warning level: the red HULL LOW line pops
        // over the pod once each time, and not while at the surface.
        if model.hullFraction < 0.25 {
            if !hullLowTold, !atSurface {
                hullLowTold = true
                hullLowToast()
            }
        } else {
            hullLowTold = false
        }

        // The save probe high over the surface saves the run when the pod
        // pulls up beside it at the probe's own height, and not as it passes
        // below it; it arms again once the pod leaves it.
        let deviceReach = abs(position.x - saveDevicePark.x)
        let deviceLift = position.y - saveDevicePark.y
        if atSurface, deviceReach < tile * 1.8,
           deviceLift > -tile * 1.0, deviceLift < saveDeviceSpan + tile * 1.0 {
            if saveDeviceReady {
                saveDeviceReady = false
                // The save device transaction folds in the live mine snapshot.
                model.saveAtDevice()
                // The probe's lens flashes bright as it records the run.
                if model.isRunLive {
                    saveFlashTime = saveFlashLength
                    saveChimeDelay = 0.35
                }
                spawnBurst(at: podNode.position,
                           color: UIColor(red: 0.36, green: 0.95, blue: 0.40, alpha: 1),
                           count: 8, speed: 70)
            }
        } else if !atSurface || deviceReach > tile * 2.6
                    || deviceLift < -tile * 2 || deviceLift > saveDeviceSpan + tile * 2 {
            saveDeviceReady = true
        }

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

    /// The pod's lamp lights the rock around it deep in the mine: the glow
    /// grows stronger below the sunlit upper mine and fades out at the
    /// surface, staying off while a shop or other overlay covers the scene.
    /// Under the low-hull warning level it dims and flickers unevenly.
    private func updateLampGlow(_ dt: Double) {
        let live = model.isRunLive
        // A damaged hull makes the lamp sputter: its brightness changes
        // unevenly every moment until the hull is repaired.
        let lowHull = model.hullFraction < 0.25
        if !lowHull {
            lampFlickerTimer = 0
            lampFlickerLevel = 1
        } else if live {
            lampFlickerTimer -= dt
            if lampFlickerTimer <= 0 {
                lampFlickerTimer = Double.random(in: 0.05...0.16)
                lampFlickerLevel = CGFloat.random(in: 0.35...1.0)
            }
        }
        guard live, !isAtSurface else {
            lampGlowLevel = 0
            lampGlowNode.alpha = 0
            lampGlowNode.isHidden = true
            return
        }
        let depth = World.feet(forY: podNode.position.y)
        let ramp = min(1, max(0, (depth - 120) / 1_800))
        let strength = CGFloat(smoothStep(ramp))
        let level = lowHull ? strength * 0.62 * lampFlickerLevel : strength
        lampGlowLevel = level
        lampGlowNode.position = podNode.position
        lampGlowNode.alpha = level * 0.55
        lampGlowNode.isHidden = level <= 0.001
    }

    /// Unbroken lava pockets close to the pod light the rock around them with
    /// a soft warm orange-red glow that pulses gently and fades with distance,
    /// so a hot pocket lights its walls before the drill breaks into it. The
    /// glows sit over the tiles and behind the pod and HUD, stay small and
    /// dim, and hide at the surface and while a menu or overlay covers the mine.
    private func updateLavaGlow(_ dt: Double) {
        guard model.isRunLive, !isAtSurface else {
            for glow in lavaGlowNodes where !glow.isHidden {
                glow.alpha = 0
                glow.isHidden = true
            }
            return
        }
        lavaGlowTime += dt
        let position = podNode.position
        let podCol = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        let reach = tile * 4.0
        var spots: [(centre: CGPoint, distance: CGFloat)] = []
        for row in (podRow - 4)...(podRow + 4) {
            for col in (podCol - 4)...(podCol + 4) {
                guard col >= 0, col < World.cols,
                      row >= 0, row < World.rows else { continue }
                guard world.kind(col: col, row: row) == .lava else { continue }
                let centre = tileCenter(col: col, row: row)
                let distance = hypot(centre.x - position.x, centre.y - position.y)
                if distance < reach {
                    spots.append((centre: centre, distance: distance))
                }
            }
        }
        spots.sort { $0.distance < $1.distance }
        for (index, glow) in lavaGlowNodes.enumerated() {
            guard index < spots.count else {
                glow.alpha = 0
                glow.isHidden = true
                continue
            }
            let spot = spots[index]
            let fade = max(0, min(1, 1 - spot.distance / reach))
            let phase = Double(index) * 0.9
            let pulse = 0.68 + 0.32 * CGFloat(sin(lavaGlowTime * 1.6 + phase))
            glow.position = spot.centre
            glow.alpha = 0.2 * fade * pulse
            glow.isHidden = glow.alpha <= 0.004
        }
    }

    /// Deep below the sunlit upper mine a soft dark vignette closes around
    /// the edges of the screen and deepens slowly with depth, so the far rock
    /// reads as darker and closer. It fades away on the climb back up, hides
    /// at the surface and stays off while an overlay covers the mine.
    private func updateDepthVignette() {
        guard model.isRunLive, !isAtSurface else {
            depthVignetteNode.alpha = 0
            depthVignetteNode.isHidden = true
            return
        }
        let depth = World.feet(forY: podNode.position.y)
        let ramp = min(1, max(0, (depth - 400) / 5_600))
        let strength = CGFloat(smoothStep(ramp)) * 0.7
        depthVignetteNode.alpha = strength
        depthVignetteNode.isHidden = strength <= 0.005
    }

    /// The pod's soft oval shadow on the floor beneath it: it lies on the
    /// nearest rock or ground below the pod, shrinking and fading as the pod
    /// rises away from it, and stays inside the open tunnel around the pod.
    /// It hides while a shop or other overlay covers the mine.
    private func updatePodShadow() {
        guard model.isRunLive else {
            podShadowNode.isHidden = true
            return
        }
        let position = podNode.position
        let col = World.col(forX: position.x)
        let podRow = World.row(forY: position.y)
        // The first solid tile below the pod's cell is the floor it floats
        // over; nothing past a few tiles down is close enough to shadow.
        let maxDrop = 3
        var floorRow: Int?
        for row in (podRow + 1)...(podRow + maxDrop) where row < World.rows {
            if world.isSolid(col: col, row: row) {
                floorRow = row
                break
            }
        }
        guard let floor = floorRow else {
            podShadowNode.isHidden = true
            return
        }
        let floorTop = World.yTop(forRow: floor)
        let gap = (position.y - Tuning.podHalfHeight) - floorTop
        let reach = tile * 2.4
        let near = max(0, min(1, 1 - gap / reach))
        guard near > 0.01 else {
            podShadowNode.isHidden = true
            return
        }
        let strength = CGFloat(smoothStep(Double(near)))
        // Stay inside the open air of the tunnel just above the floor.
        let airRow = floor - 1
        var left = col
        var right = col
        while left - 1 >= 0, !world.isSolid(col: left - 1, row: airRow) { left -= 1 }
        while right + 1 < World.cols, !world.isSolid(col: right + 1, row: airRow) { right += 1 }
        let minX = CGFloat(left) * tile
        let maxX = CGFloat(right + 1) * tile
        let scale = 0.55 + 0.45 * strength
        let halfWidth = min(tile * 0.57 * scale, (maxX - minX) / 2)
        let centreX = min(max(position.x, minX + halfWidth), maxX - halfWidth)
        podShadowNode.position = CGPoint(x: centreX, y: floorTop + 1)
        podShadowNode.size = CGSize(width: halfWidth * 2, height: 13 * scale)
        podShadowNode.alpha = 0.55 * strength
        podShadowNode.isHidden = false
    }

    /// The red rim around the screen when the pod's hull is hit: it flashes
    /// in at once, strongest for a heavier hit, and fades away within half a
    /// second. It stays quiet at the surface and under overlays.
    private func updateDamageRim(_ dt: Double) {
        guard model.isRunLive, !isAtSurface, damageRimTime > 0 else {
            damageRimTime = 0
            damageRimNode.alpha = 0
            damageRimNode.isHidden = true
            return
        }
        damageRimTime = max(0, damageRimTime - dt)
        let remaining = CGFloat(damageRimTime / damageRimLength)
        // It snaps in over a blink and then ebbs away.
        let attack = min(1, (1 - remaining) * 18)
        let fade = pow(remaining, 1.7)
        damageRimNode.alpha = damageRimStrength * attack * fade
        damageRimNode.isHidden = damageRimTime <= 0
    }

    /// Damages the hull and, down in the mine, pulses the red rim around the
    /// screen so the hit reads at the edges as well as on the HUD.
    private func hurtHull(_ amount: Double) {
        model.damageHull(amount)
        guard amount > 0, !isAtSurface, model.isRunLive else { return }
        let strength = CGFloat(min(1, max(0.35, amount / 40))) * 0.8
        damageRimStrength = damageRimTime > 0 ? max(damageRimStrength, strength) : strength
        damageRimTime = damageRimLength
    }

    /// Deep in the mine a few tiny pale specks of rock dust drift slowly and
    /// unevenly inside the pod's lamp glow, each fading in and out as it
    /// wanders a short way before disappearing. They hide at the surface and
    /// while a shop or other overlay covers the mine.
    private func updateDustMotes(_ dt: Double) {
        guard model.isRunLive, !isAtSurface, lampGlowLevel > 0.02 else {
            for mote in dustMotes where !mote.node.isHidden {
                mote.node.alpha = 0
                mote.node.isHidden = true
            }
            return
        }
        moteTime += dt
        let pod = podNode.position
        let glowRadius: CGFloat = 116
        for index in dustMotes.indices {
            dustMotes[index].age += dt
            if dustMotes[index].age >= dustMotes[index].life {
                respawnDustMote(index)
            }
            var mote = dustMotes[index]
            // The drift wavers gently, so the specks float unevenly.
            let swayX = CGFloat(sin(moteTime * 0.9 + mote.phase)) * 2.5
            let swayY = CGFloat(cos(moteTime * 0.7 + mote.phase)) * 2.0
            mote.position.x += (mote.drift.dx + swayX) * CGFloat(dt)
            mote.position.y += (mote.drift.dy + swayY) * CGFloat(dt)
            dustMotes[index] = mote
            let dx = mote.position.x - pod.x
            let dy = mote.position.y - pod.y
            let distance = sqrt(dx * dx + dy * dy)
            if distance > glowRadius + 24 {
                respawnDustMote(index)
                continue
            }
            // Fade in as it appears, out as it goes, dimmer toward the edge.
            let t = CGFloat(mote.age / max(0.001, mote.life))
            let fade = max(0, min(1, min(t / 0.18, (1 - t) / 0.25)))
            let edge = max(0, min(1, (glowRadius - distance) / 36))
            mote.node.position = mote.position
            mote.node.alpha = fade * 0.5 * lampGlowLevel * edge
            mote.node.isHidden = mote.node.alpha <= 0.005
        }
    }

    /// Puts a dust mote back in the lit air around the pod at a fresh spot
    /// with a new slow drift, so the specks keep coming and going unevenly.
    private func respawnDustMote(_ index: Int) {
        let node = dustMotes[index].node
        let angle = CGFloat.random(in: 0..<(2 * CGFloat.pi))
        let radius = CGFloat.random(in: 18...78)
        let point = CGPoint(x: podNode.position.x + cos(angle) * radius,
                            y: podNode.position.y + sin(angle) * radius)
        let heading = CGFloat.random(in: 0..<(2 * CGFloat.pi))
        let speed = CGFloat.random(in: 3...8)
        node.position = point
        node.alpha = 0
        dustMotes[index] = DustMote(node: node, position: point,
                                    drift: CGVector(dx: cos(heading) * speed,
                                                    dy: sin(heading) * speed),
                                    phase: Double.random(in: 0..<(2 * Double.pi)),
                                    age: 0, life: Double.random(in: 3.0...6.0))
    }

    /// The guardian's wake rumble rolls through its intro and dies away as
    /// the fight begins; it falls silent when an overlay covers the hall.
    private func updateBossWake() {
        guard model.isRunLive, boss != nil, bossAction == .intro else {
            AudioEngine.shared.setBossWake(0)
            return
        }
        let progress = min(1, max(0, bossActionTime / BossClip.intro))
        let rise = min(1, progress / 0.2)
        let fall = max(0, 1 - progress)
        AudioEngine.shared.setBossWake(Float(rise * fall * fall))
    }

    /// The guardian's health bar over its head: a short dark backing with a
    /// red fill that drains as the pod's hits land, hidden until the fight.
    private func buildBossBar() {
        bossBarNode.zPosition = 16
        bossBarNode.isHidden = true

        let back = SKSpriteNode(texture: PixelArtFactory.particle(),
                                 size: CGSize(width: bossBarWidth + 4, height: 8))
        back.color = UIColor(white: 0.05, alpha: 0.7)
        back.colorBlendFactor = 1
        bossBarNode.addChild(back)

        bossBarFill.texture = PixelArtFactory.particle()
        bossBarFill.size = CGSize(width: bossBarWidth, height: 4)
        bossBarFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        bossBarFill.position = CGPoint(x: -bossBarWidth / 2, y: 0)
        bossBarFill.color = UIColor(red: 0.95, green: 0.2, blue: 0.22, alpha: 1)
        bossBarFill.colorBlendFactor = 1
        bossBarNode.addChild(bossBarFill)

        worldNode.addChild(bossBarNode)
    }

    /// Keeps the guardian's health bar over its head: the red fill drains
    /// with the hits the pod lands, runs dry when its first stage breaks and
    /// fills again for its true form. The bar hides once the fight ends or an
    /// overlay covers the scene.
    private func updateBossBar() {
        guard let node = boss, model.isRunLive else {
            bossBarNode.isHidden = true
            return
        }
        let fraction = CGFloat(max(0, min(1, bossHP / max(1, bossMaxHP))))
        bossBarNode.isHidden = false
        bossBarNode.position = CGPoint(x: node.position.x, y: node.position.y + 72)
        bossBarFill.size = CGSize(width: bossBarWidth * fraction, height: 4)
        bossBarFill.isHidden = fraction <= 0.001
    }

    /// The guardian's health pool for the form it is in: Mr. Natas is the
    /// shorter first stage and the true form is the longer, harder second.
    private var bossMaxHP: Double {
        bossForm == .natas ? Boss.firstFormHealth : Boss.trueFormHealth
    }

    private func updateBoss(_ dt: Double) {
        // The guardian's clips hold wherever they are while a menu or overlay
        // covers the hall, matching its frozen attack clock.
        boss?.isPaused = !model.isRunLive
        guard model.isRunLive else { return }
        let podRow = World.row(forY: podNode.position.y)

        if boss != nil, podRow < Boss.chamberRow - 4 {
            removeBoss()
        }
        if boss == nil, !model.save.defeatedBoss, podRow >= Boss.chamberRow {
            spawnBoss()
        }

        updateFireballs(dt)
        guard let node = boss, let action = bossAction else { return }

        bossTime += dt
        bossActionTime += dt
        bossStrikeCooldown = max(0, bossStrikeCooldown - dt)
        bossRamCooldown = max(0, bossRamCooldown - dt)

        let podPosition = podNode.position
        let step = CGFloat(dt)

        switch action {
        case .intro, .appearing, .dying:
            // The guardian holds its ground through its intro, its true form's
            // appearance and its death.
            turnBoss(node, at: podPosition.x)
            if action == .intro, bossActionTime >= BossClip.intro {
                beginWandering()
            } else if action == .appearing, bossActionTime >= BossClip.appear {
                beginWandering()
            } else if action == .dying, bossActionTime >= BossClip.death {
                finishBossDeath(node)
            }

        case .walk:
            // The guardian drifts toward the pod and bobs through the hall.
            turnBoss(node, at: podPosition.x)
            driftBoss(node, toward: podPosition, dt: dt)
            bossAttackCooldown -= dt
            if bossAttackCooldown <= 0 {
                setBossAction(nextBossAttack())
            }

        case .stick:
            turnBoss(node, at: podPosition.x)
            if !bossStruck, BossClip.stickHit.contains(bossActionTime),
               inFront(of: node, pod: podPosition, reach: BossClip.stickReach) {
                bossStruck = true
                bossStrike(node, pod: podPosition, damage: Boss.stickDamage)
            }
            if bossActionTime >= BossClip.stick {
                beginWandering()
            }

        case .laser:
            if bossActionTime < BossClip.laserBeam.upperBound {
                // The eye-laser sweeps round the hall as it fires.
                bossLaserAngle += bossLaserSpin * BossClip.laserSpin * step
                bossBeam?.zRotation = bossLaserAngle - .pi / 2
            }
            if BossClip.laserBeam.contains(bossActionTime), !bossLaserStruck,
               inBeam(from: node.position, angle: bossLaserAngle, pod: podPosition) {
                bossLaserStruck = true
                bossStrike(node, pod: podPosition, damage: Boss.laserDamage)
            }
            if bossActionTime >= BossClip.laser {
                beginWandering()
            }

        case .arm:
            turnBoss(node, at: podPosition.x)
            if !bossStruck, BossClip.armHit.contains(bossActionTime),
               inFront(of: node, pod: podPosition, reach: BossClip.armReach) {
                bossStruck = true
                bossStrike(node, pod: podPosition, damage: Boss.armDamage)
            }
            if bossActionTime >= BossClip.arm {
                beginWandering()
            }

        case .fireball:
            turnBoss(node, at: podPosition.x)
            if !bossStruck, bossActionTime >= BossClip.fireballLaunch {
                bossStruck = true
                launchFireball(from: node, toward: podPosition)
            }
            if bossActionTime >= BossClip.fireball {
                beginWandering()
            }
        }

        // Touching the guardian hurts while it is not falling.
        guard let current = boss, bossAction != .dying else { return }
        let bossRect = bossBox(at: current.position)
        guard bossRect.intersects(bodyRect(at: podPosition)) else { return }

        if bossStrikeCooldown <= 0 {
            bossStrikeCooldown = Boss.contactCooldown
            hurtHull(Boss.contactDamage)
            let away: CGFloat = podPosition.x < current.position.x ? -1 : 1
            velocity = CGVector(dx: away * 320, dy: 160)
            AudioEngine.shared.play(.bossHit, volume: 0.6)
            model.runTap(.blast)
        }

        // Drilling into the guardian cuts it down: only a firm push toward
        // its body bites, one bite per cooldown, and the drill tier sets the
        // damage without the cutting speed multiplying it.
        let input = model.input.direction
        let towardBoss = (current.position.x - podPosition.x) * input.dx
            + (current.position.y - podPosition.y) * input.dy
        if bossRamCooldown <= 0, model.fuel > 0.01,
           hypot(input.dx, input.dy) > 0.5, towardBoss > 0 {
            bossRamCooldown = Boss.ramCooldown
            spawnBurst(at: podPosition, color: UIColor(red: 0.8, green: 0.5, blue: 1, alpha: 1),
                       count: 10, speed: 140)
            AudioEngine.shared.play(.drillHit)
            model.runTap(.breach)
            damageBoss(Boss.ramDamage(drillTier: model.tier(.drill)))
        }
    }

    private func bossBox(at position: CGPoint) -> CGRect {
        CGRect(x: position.x - 44, y: position.y - 44, width: 88, height: 88)
    }

    private func spawnBoss() {
        removeBoss()
        // The original guardian is a 150x200 sprite: three tiles wide, four tall.
        let node = SKSpriteNode(texture: PixelArtFactory.bossNatasIntro(),
                                size: CGSize(width: 90, height: 120))
        node.position = CGPoint(x: World.widthPoints / 2, y: (chamberTop + chamberBottom) / 2)
        node.zPosition = 15
        worldNode.addChild(node)
        boss = node
        bossHP = Boss.firstFormHealth
        bossTime = 0
        bossLastAttack = .walk
        // The original's intro: Mr. Natas stands in before the fight starts.
        setBossAction(.intro)
        model.setBossHealth(bossHP)
        model.flash("Something huge is waking in the hall below")
        AudioEngine.shared.play(.bossHit)
    }

    /// Starts one of the guardian's actions, with its frames from the original.
    private func setBossAction(_ action: BossAction) {
        guard let node = boss else { return }
        bossAction = action
        bossActionTime = 0
        bossStruck = false
        switch action {
        case .stick, .laser, .arm, .fireball:
            bossLastAttack = action
        case .intro, .appearing, .walk, .dying:
            break
        }
        node.removeAction(forKey: "boss")
        if action != .arm {
            retractBossArm()
        }
        if action != .laser {
            hideLaser()
        }
        if action == .dying {
            removeFireballs()
        }
        switch action {
        case .intro:
            node.texture = PixelArtFactory.bossNatasIntro()
        case .appearing:
            node.texture = PixelArtFactory.bossAppearing()
        case .walk:
            let frames = bossForm == .trueForm ? PixelArtFactory.bossWalkFrames()
                                              : PixelArtFactory.bossNatasWalkFrames()
            guard frames.count > 1 else {
                node.texture = PixelArtFactory.boss()
                return
            }
            node.texture = frames[0]
            node.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                               timePerFrame: 0.12,
                                                               resize: false,
                                                               restore: true)),
                     withKey: "boss")
        case .stick:
            runBossFrames(node, PixelArtFactory.bossStickFrames(),
                          time: BossClip.stick / 18)
        case .laser:
            // Five frames raise the beam, it holds while firing, then four
            // put it away, as the original's clip runs.
            let frames = PixelArtFactory.bossLaserFrames()
            guard frames.count >= 9 else {
                runBossFrames(node, frames, time: 0.1)
                return
            }
            node.texture = frames[0]
            node.run(SKAction.sequence([
                SKAction.animate(with: Array(frames[0..<5]),
                                 timePerFrame: BossClip.laserRaise / 5,
                                 resize: false, restore: false),
                SKAction.wait(forDuration: BossClip.laserBeam.upperBound - BossClip.laserRaise),
                SKAction.animate(with: Array(frames[5..<9]),
                                 timePerFrame: (BossClip.laser - BossClip.laserBeam.upperBound) / 4,
                                 resize: false, restore: false),
            ]), withKey: "boss")
            aimLaser(node)
        case .arm:
            runBossFrames(node, PixelArtFactory.bossArmBodyFrames(), time: 0.2)
            extendBossArm()
        case .fireball:
            runBossFrames(node, PixelArtFactory.bossFireballFrames(),
                          time: BossClip.fireball / 16)
        case .dying:
            if bossForm == .trueForm {
                runBossFrames(node, PixelArtFactory.bossTrueFormDeathFrames(),
                              time: BossClip.death / 11)
            } else {
                node.texture = PixelArtFactory.bossNatasDeath()
            }
        }
    }

    /// Plays a clip once on the guardian, holding its last frame.
    private func runBossFrames(_ node: SKSpriteNode, _ frames: [SKTexture],
                               time: TimeInterval) {
        guard frames.count > 1 else {
            node.texture = frames.first ?? PixelArtFactory.boss()
            return
        }
        node.run(SKAction.animate(with: frames, timePerFrame: time,
                                   resize: false, restore: false),
                 withKey: "boss")
    }

    private func beginWandering() {
        setBossAction(.walk)
        bossAttackCooldown = bossForm == .natas
            ? Double.random(in: 0.75...1.15)
            : Double.random(in: 0.85...1.3)
    }

    /// Alternates the guardian's two attacks in each form so it keeps up the
    /// pressure between clear windups instead of rolling idle turns.
    private func nextBossAttack() -> BossAction {
        switch bossForm {
        case .natas:
            return bossLastAttack == .stick ? .laser : .stick
        case .trueForm:
            return bossLastAttack == .arm ? .fireball : .arm
        }
    }

    private func turnBoss(_ node: SKSpriteNode, at podX: CGFloat) {
        node.xScale = podX < node.position.x ? -1 : 1
    }

    private func driftBoss(_ node: SKSpriteNode, toward pod: CGPoint, dt: Double) {
        let step = CGFloat(dt)
        let dx = pod.x - node.position.x
        var x = node.position.x + max(-85, min(85, dx * 1.2)) * step
        x = min(max(x, 48), World.widthPoints - 48)
        let midY = (chamberTop + chamberBottom) / 2
        let amplitude = (chamberTop - chamberBottom) / 2 - 70
        let y = midY + CGFloat(sin(bossTime * 1.4)) * amplitude
        node.position = CGPoint(x: x, y: y)
    }

    /// True when the pod is in front of the guardian, within its reach.
    private func inFront(of node: SKSpriteNode, pod: CGPoint, reach: CGFloat) -> Bool {
        let facing: CGFloat = node.xScale < 0 ? -1 : 1
        let dx = (pod.x - node.position.x) * facing
        let dy = pod.y - node.position.y
        return dx > 0 && dx <= reach && abs(dy) <= World.tile * 2.2
    }

    /// True when the pod lies in the sweep of the eye-laser's beam.
    private func inBeam(from origin: CGPoint, angle: CGFloat, pod: CGPoint) -> Bool {
        let dx = pod.x - origin.x
        let dy = pod.y - origin.y
        let along = dx * cos(angle) + dy * sin(angle)
        let across = abs(-dx * sin(angle) + dy * cos(angle))
        return along > 0 && along <= BossClip.laserReach && across <= World.tile * 1.1
    }

    /// A blow has landed: the pod takes the damage and is knocked away.
    private func bossStrike(_ node: SKSpriteNode, pod: CGPoint, damage: Double) {
        hurtHull(damage)
        let away: CGFloat = pod.x < node.position.x ? -1 : 1
        velocity = CGVector(dx: away * 300, dy: 140)
        spawnBurst(at: pod, color: UIColor(red: 0.8, green: 0.5, blue: 1, alpha: 1),
                   count: 10, speed: 140)
        AudioEngine.shared.play(.bossHit, volume: 0.6)
        model.runTap(.blast)
    }

    /// Aims the eye-laser toward the pod (up to a quarter turn off) and
    /// sets which way it sweeps.
    private func aimLaser(_ node: SKSpriteNode) {
        let pod = podNode.position
        let offset = CGFloat.random(in: -1...1)
        bossLaserAngle = atan2(pod.y - node.position.y, pod.x - node.position.x)
            + offset * .pi / 2
        bossLaserSpin = offset <= 0 ? -1 : 1
        bossLaserStruck = false

        hideLaser()
        let beam = SKSpriteNode(texture: PixelArtFactory.glow(),
                                size: CGSize(width: BossClip.laserReach, height: 14))
        beam.anchorPoint = CGPoint(x: 0, y: 0.5)
        beam.position = node.position
        beam.zRotation = bossLaserAngle
        beam.color = UIColor(red: 1, green: 0.35, blue: 0.45, alpha: 1)
        beam.colorBlendFactor = 1
        beam.zPosition = 16
        let frames = PixelArtFactory.bossBeamFrames()
        if frames.count > 1 {
            beam.texture = frames[0]
            beam.size = CGSize(width: 60, height: 247)
            beam.anchorPoint = CGPoint(x: 0.5, y: 0)
            beam.position = node.position
            beam.zRotation = bossLaserAngle - .pi / 2
            beam.colorBlendFactor = 0
            beam.run(SKAction.repeatForever(SKAction.animate(with: frames,
                                                               timePerFrame: BossClip.laserBeam.upperBound / 33,
                                                               resize: false,
                                                               restore: true)),
                     withKey: "beam")
        }
        worldNode.addChild(beam)
        bossBeam = beam
    }

    private func hideLaser() {
        bossBeam?.removeFromParent()
        bossBeam = nil
    }

    /// The true form's arm is pushed out of its shoulder and pulled back in.
    private func extendBossArm() {
        guard let node = boss else { return }
        retractBossArm()
        let pivot = SKNode()
        // The shoulder sits high on the creature, on the flank it turns.
        pivot.position = CGPoint(x: -World.tile * 0.35, y: World.tile * 1.45)
        node.addChild(pivot)
        let frames = PixelArtFactory.bossArmFrames()
        let arm = SKSpriteNode(texture: frames.first ?? PixelArtFactory.boss(),
                                size: CGSize(width: 12.6, height: 79.8))
        arm.anchorPoint = CGPoint(x: 0.5, y: 1)
        arm.position = .zero
        arm.zPosition = 1
        pivot.addChild(arm)
        if frames.count > 1 {
            arm.run(SKAction.sequence([
                SKAction.wait(forDuration: 0.6),
                SKAction.animate(with: frames, timePerFrame: 0.05,
                                 resize: false, restore: false),
                SKAction.wait(forDuration: 0.6),
                SKAction.animate(with: Array(frames.reversed()), timePerFrame: 0.05,
                                 resize: false, restore: false),
            ]), withKey: "arm")
        }
        bossArmPivot = pivot
        bossArm = arm
    }

    private func retractBossArm() {
        bossArmPivot?.removeFromParent()
        bossArmPivot = nil
        bossArm = nil
    }

    /// The true form spits a fireball at the miner.
    private func launchFireball(from node: SKSpriteNode, toward pod: CGPoint) {
        let origin = CGPoint(x: node.position.x, y: node.position.y + 16)
        let dx = pod.x - origin.x
        let dy = pod.y - origin.y
        let length = max(1, hypot(dx, dy))
        let fireball = SKSpriteNode(texture: PixelArtFactory.fireball(),
                                     size: CGSize(width: 22, height: 22))
        fireball.position = origin
        fireball.zPosition = 16
        worldNode.addChild(fireball)
        fireballs.append((node: fireball,
                          velocity: CGVector(dx: dx / length * BossClip.fireballSpeed,
                                             dy: dy / length * BossClip.fireballSpeed),
                          life: BossClip.fireballLife))
        AudioEngine.shared.play(.bossHit, volume: 0.5)
    }

    private func updateFireballs(_ dt: Double) {
        guard !fireballs.isEmpty else { return }
        var kept: [(node: SKSpriteNode, velocity: CGVector, life: Double)] = []
        for var fireball in fireballs {
            fireball.life -= dt
            fireball.node.position = CGPoint(x: fireball.node.position.x + fireball.velocity.dx * CGFloat(dt),
                                              y: fireball.node.position.y + fireball.velocity.dy * CGFloat(dt))
            let podPosition = podNode.position
            let hitPod = abs(fireball.node.position.x - podPosition.x) < 24
                && abs(fireball.node.position.y - podPosition.y) < 24
            let hitRock = collides(fireball.node.position)
            if hitPod {
                hurtHull(Boss.fireballDamage)
                spawnBurst(at: fireball.node.position,
                           color: UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1),
                           count: 10, speed: 160)
                AudioEngine.shared.play(.bossHit, volume: 0.6)
                model.runTap(.blast)
                fireball.node.removeFromParent()
            } else if hitRock || fireball.life <= 0 {
                spawnBurst(at: fireball.node.position,
                           color: UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1),
                           count: 5, speed: 90)
                fireball.node.removeFromParent()
            } else {
                kept.append(fireball)
            }
        }
        fireballs = kept
    }

    private func removeFireballs() {
        for fireball in fireballs {
            fireball.node.removeFromParent()
        }
        fireballs.removeAll()
    }

    private func damageBoss(_ amount: Double) {
        guard boss != nil, let action = bossAction, !model.save.defeatedBoss,
              action != .dying, bossHP > 0 else { return }
        bossHP = max(0, bossHP - amount)
        model.setBossHealth(bossHP)
        if bossHP <= 0 {
            // The guardian plays its death before anything else happens.
            setBossAction(.dying)
            AudioEngine.shared.play(.bossHit, volume: 0.8)
        }
    }

    /// The guardian's death has played out: Mr. Natas gives way to his true
    /// form, and that form's death pays out the bounty and shows the victory.
    private func finishBossDeath(_ node: SKSpriteNode) {
        guard boss === node else { return }
        let position = node.position
        spawnBurst(at: position, color: UIColor(red: 0.7, green: 0.3, blue: 1, alpha: 1),
                   count: 60, speed: 340)
        if bossForm == .natas {
            bossForm = .trueForm
            bossLastAttack = .walk
            bossHP = Boss.trueFormHealth
            model.setBossHealth(bossHP)
            node.position = CGPoint(x: position.x, y: (chamberTop + chamberBottom) / 2)
            setBossAction(.appearing)
            AudioEngine.shared.play(.bossHit, volume: 0.8)
            // The true form breaks out: a soft two-tone alert reads in the
            // hall, while the fight runs and no overlay covers the scene.
            AudioEngine.shared.play(.guardianAlert, volume: 0.6)
            model.runTap(.breach)
        } else {
            node.removeFromParent()
            boss = nil
            bossAction = nil
            model.clearBoss()
            model.defeatBoss(bounty: Boss.bounty)
        }
    }

    private func removeBoss() {
        retractBossArm()
        removeFireballs()
        hideLaser()
        boss?.removeFromParent()
        boss = nil
        bossAction = nil
        bossForm = .natas
        bossLastAttack = .walk
        bossHP = Boss.firstFormHealth
        model.clearBoss()
    }
}
