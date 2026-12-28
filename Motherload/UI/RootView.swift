//
//  RootView.swift
//  Motherload
//
//  SwiftUI shell: the SpriteKit view with the HUD, touch controls, menu and
//  end-of-run overlays on top of it.
//

import SwiftUI
import SpriteKit

struct RootView: View {
    @StateObject private var model: GameViewModel
    @Environment(\.scenePhase) private var scenePhase
    private let scene: GameScene

    init() {
        let model = GameViewModel()
        _model = StateObject(wrappedValue: model)
        let scene = GameScene(model: model, size: CGSize(width: 390, height: 844))
        scene.scaleMode = .resizeFill
        self.scene = scene
        // Any save taken while a run is live records the mine as it stands,
        // so a mid-dive save or backgrounding keeps every tunnel dug.
        model.liveWorld = { [weak scene] in scene?.liveWorldState }
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene)
                .ignoresSafeArea()

            if !model.showingIntro {
                VStack(spacing: 8) {
                    HUDView()
                    Spacer()
                    if let building = model.nearBuilding, model.activeBuilding == nil {
                        Button {
                            model.activeBuilding = building
                        } label: {
                            Label("Enter \(building.displayName)", systemImage: building.symbolName)
                                .font(GameFont.font(.hud, size: 13))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(uiColor: building.tint))
                    }
                    HStack(alignment: .bottom) {
                        VirtualStick()
                        Spacer()
                        ConsumableBar()
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if model.showingIntro {
                IntroIris()
            }
            if model.showingMenu {
                MenuView()
            }
            if let transmission = model.activeTransmission {
                TransmissionOverlay(message: transmission.message,
                                    speaker: transmission.speaker,
                                    picture: transmission.picture,
                                    interference: model.transmissionInterference) {
                    model.dismissTransmission()
                }
            }
            if model.showingVictory {
                VictoryView()
            }
            if model.showingGameOver {
                GameOverView()
            }
            if model.showingInventory {
                InventoryView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingHelp {
                HelpView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingOptions {
                OptionsView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingLeaderboard {
                LeaderboardView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if let mode = model.slotPickerMode {
                SlotPickerView(mode: mode)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingPause {
                PauseView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .fullScreenCover(item: $model.activeBuilding) { kind in
            ShopOverlay(kind: kind) {
                model.activeBuilding = nil
            }
        }
        .environmentObject(model)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                model.saveProgress()
                AudioEngine.shared.handleBackgrounding()
            case .active:
                AudioEngine.shared.handleForegrounding()
                model.pauseRun()
            default:
                break
            }
        }
        .onAppear {
            updateMusic()
        }
        .onChange(of: model.activeBuilding?.rawValue) { _ in updateMusic() }
        .onChange(of: model.activeTransmission?.id) { _ in updateMusic() }
        .onChange(of: model.showingMenu) { _ in updateMusic() }
        .onChange(of: model.bossActive) { _ in updateMusic() }
        .onChange(of: model.showingVictory) { _ in updateMusic() }
        .onChange(of: model.showingGameOver) { _ in updateMusic() }
    }

    /// The title screen plays the home music, the shops play the shop music
    /// while one is open, and the end-of-run cards fall quiet.
    private func updateMusic() {
        if model.showingMenu {
            AudioEngine.shared.setMusic(.home)
        } else if model.showingGameOver || model.showingVictory {
            AudioEngine.shared.setMusic(nil)
        } else if model.activeBuilding != nil {
            AudioEngine.shared.setMusic(.shop)
        } else if model.bossActive {
            AudioEngine.shared.setMusic(.boss)
        } else {
            AudioEngine.shared.setMusic(.level)
        }
        // The intercom and the shop panels lower the music while they cover
        // the mine, so their sounds read clearly over it.
        AudioEngine.shared.duckMusic(model.activeTransmission != nil
            || model.activeBuilding != nil)
    }
}

// MARK: - HUD

struct HUDView: View {
    @EnvironmentObject var model: GameViewModel
    @State private var moneyGlowing = false
    @State private var depthPulsing = false
    @State private var hullGlowing = false

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        TankMeter(label: "Hull", fraction: model.hullFraction,
                                  value: Int(model.hull),
                                  tint: hullGlowing
                                      ? Color(red: 0.36, green: 0.95, blue: 0.40)
                                      : Color(red: 0.93, green: 0.22, blue: 0.26),
                                  blinking: model.hullFraction < 0.25 && !model.isAtSurface)
                            .onChange(of: model.hullHealPulse) { _ in pulseHull() }
                        TankMeter(label: "Fuel", fraction: model.fuelFraction,
                                  value: Int(model.fuel),
                                  tint: Color(red: 0.86, green: 0.66, blue: 0.22),
                                  levelMarks: true,
                                  blinking: model.isLowOnFuel,
                                  markerFraction: fuelToClimbFraction)
                        Text(model.save.totalEarned.formatted())
                            .font(GameFont.font(.hud, size: 14))
                            .foregroundColor(.yellow)
                            .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                    }
                    Text("\(Int(model.depth)) ft.")
                        .font(GameFont.font(.hud, size: 12))
                        .foregroundColor(.white)
                        .shadow(color: depthPulsing ? Color.white.opacity(0.95)
                                                     : Color.black.opacity(0.6),
                                radius: depthPulsing ? 4 : 1, x: 0, y: 1)
                        .scaleEffect(depthPulsing ? 1.3 : 1)
                        .onChange(of: model.depthPulse) { _ in pulseDepth() }
                    GaugeBar(label: "CARGO", fraction: model.cargoCapacityFraction, tint: .orange)
                        .frame(width: 140)
                    HStack(spacing: 6) {
                        CargoIcons()
                        if model.cargoUnitCount > 0 {
                            // What the mineral processor would pay for the ore
                            // aboard, beside its icons and hidden while empty.
                            Text("$" + model.cargoValue().formatted())
                                .font(GameFont.font(.hud, size: 10))
                                .foregroundColor(.yellow)
                                .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
                Spacer()
                Text("$" + model.money.formatted())
                    .font(GameFont.font(.hud, size: 19))
                    .foregroundColor(moneyGlowing
                        ? Color(red: 0.36, green: 0.95, blue: 0.40)
                        : .yellow)
                    .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .scaleEffect(moneyGlowing ? 1.12 : 1)
                    .onChange(of: model.bonusPulse) { _ in pulseMoney() }
                Spacer()
                HStack(spacing: 0) {
                    Button {
                        model.showingInventory = true
                    } label: {
                        HudIcon("INV", systemImage: "shippingbox.fill", art: "hud_inventory")
                    }
                    .buttonStyle(.plain)
                    Button {
                        model.showingOptions = true
                    } label: {
                        HudIcon("OPTIONS", systemImage: "gearshape.fill", art: "hud_options")
                    }
                    .buttonStyle(.plain)
                    .offset(y: 4)
                    Button {
                        model.showingHelp = true
                    } label: {
                        HudIcon("HELP", systemImage: "questionmark.circle.fill", art: "hud_help")
                    }
                    .buttonStyle(.plain)
                    .offset(y: -4)
                }
            }

            if model.isAtSurface && model.activeBuilding == nil && model.statusMessage == nil {
                Text("SAVE GAME")
                    .font(GameFont.font(.hud, size: 12))
                    .foregroundColor(Color(red: 0.36, green: 0.95, blue: 0.40))
            }

            if let message = model.statusMessage {
                Text(message)
                    .font(GameFont.font(.hud, size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
            }
        }
    }

    /// Where on the fuel tank the climb back to the surface from the pod's
    /// current depth begins, as a fraction of the tank; nil at the surface.
    private var fuelToClimbFraction: Double? {
        guard !model.isAtSurface, model.maxFuel > 0 else { return nil }
        let needed = model.fuelToClimb(toSurfaceFrom: model.depth)
        return min(1, max(0, needed / model.maxFuel))
    }

    /// Pulses the depth readout white for a moment as the pod passes a whole
    /// thousand feet, then settles it back.
    private func pulseDepth() {
        withAnimation(.easeOut(duration: 0.1)) {
            depthPulsing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeInOut(duration: 0.25)) {
                depthPulsing = false
            }
        }
    }

    /// Pulses the money reading green for a moment as Mr. Natas's bonus lands,
    /// then settles it back to its usual yellow.
    private func pulseMoney() {
        withAnimation(.easeOut(duration: 0.12)) {
            moneyGlowing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(.easeInOut(duration: 0.35)) {
                moneyGlowing = false
            }
        }
    }

    /// Pulses the hull tank green for a moment as the hull repair nanobots
    /// patch the pod, then settles it back to its usual red.
    private func pulseHull() {
        withAnimation(.easeOut(duration: 0.1)) {
            hullGlowing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(.easeInOut(duration: 0.35)) {
                hullGlowing = false
            }
        }
    }
}

/// The original's Hull and Fuel tanks in the top-left corner: a tube that fills
/// up with the value and the number written beside it.
struct TankMeter: View {
    let label: String
    let fraction: Double
    let value: Int
    let tint: Color
    /// The original marks the fuel tank with an F at the top and an E at the
    /// bottom, so how much is left reads at a glance.
    var levelMarks: Bool = false
    /// True while the tank warns that it is low: it pulses dim and bright.
    var blinking: Bool = false
    /// Where on the tank the fuel needed to climb home sits, as a fraction:
    /// drawn as a small light line across the tube, left off when nil.
    var markerFraction: Double? = nil
    @State private var dimmed = false

    var body: some View {
        VStack(spacing: 1) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.45))
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(tint)
                    .frame(height: max(3, CGFloat(max(0, min(1, fraction))) * 30))
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Color.white.opacity(0.5), lineWidth: 1)
                if let marker = markerFraction {
                    Rectangle()
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 18, height: 2)
                        .shadow(color: .black.opacity(0.8), radius: 1, x: 0, y: 1)
                        .offset(y: -CGFloat(max(0, min(1, marker))) * 30)
                }
            }
            .frame(width: 22, height: 34)
            .overlay(alignment: .leading) {
                if levelMarks {
                    VStack(spacing: 0) {
                        Text("F")
                        Spacer(minLength: 0)
                        Text("E")
                    }
                    .font(GameFont.font(.hud, size: 8))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.8), radius: 1, x: 0, y: 1)
                    .padding(.leading, 4)
                    .padding(.vertical, 3)
                }
            }
            .opacity(blinking && dimmed ? 0.35 : 1)
            .overlay(alignment: .topTrailing) {
                Text("\(value)")
                    .font(GameFont.font(.hud, size: 9))
                    .foregroundColor(.white)
                    .offset(x: 15, y: -1)
            }
            Text(label)
                .font(GameFont.font(.hud, size: 8))
                .foregroundColor(.white)
        }
        .onAppear { startPulseIfNeeded() }
        .onChange(of: blinking) { _ in
            if blinking {
                startPulseIfNeeded()
            } else {
                withAnimation(.easeInOut(duration: 0.12)) {
                    dimmed = false
                }
            }
        }
    }

    /// Pulses the tank dim and bright twice a second while it is warning.
    private func startPulseIfNeeded() {
        guard blinking else { return }
        withAnimation(.easeInOut(duration: 0.25).repeatForever(autoreverses: true)) {
            dimmed = true
        }
    }
}

/// A HUD button in the top-right corner, drawn with the original's icon art.
struct HudIcon: View {
    private let title: String
    private let systemImage: String
    private let art: String

    init(_ title: String, systemImage: String, art: String) {
        self.title = title
        self.systemImage = systemImage
        self.art = art
    }

    var body: some View {
        Group {
            if let image = PixelArtFactory.bundledImage(art) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                VStack(spacing: 1) {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .bold))
                    Text(title)
                        .font(GameFont.font(.hud, size: 7))
                        .lineLimit(1)
                }
                .foregroundColor(.white)
                .frame(width: 42, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(red: 0.25, green: 0.62, blue: 0.28).opacity(0.88))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.black.opacity(0.55), lineWidth: 1)
                )
            }
        }
        .frame(width: 44, height: 36)
        .contentShape(Rectangle())
    }
}

/// The ore in the cargo bay, shown with the original game's ore icons.
struct CargoIcons: View {
    @EnvironmentObject var model: GameViewModel

    private struct Line: Identifiable {
        let ore: OreKind
        let count: Int
        var id: String { ore.rawValue }
    }

    private var lines: [Line] {
        model.save.cargo.compactMap { key, count in
            guard let ore = OreKind(rawValue: key), count > 0 else { return nil }
            return Line(ore: ore, count: count)
        }
        .sorted { $0.ore.value > $1.ore.value }
    }

    var body: some View {
        if !lines.isEmpty {
            HStack(spacing: 4) {
                ForEach(lines.prefix(4)) { line in
                    HStack(spacing: 1) {
                        if let icon = PixelArtFactory.bundledImage("cargo_\(line.ore.rawValue)") {
                            Image(uiImage: icon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                        }
                        Text("\(line.count)")
                            .font(GameFont.font(.hud, size: 10))
                            .foregroundColor(.white)
                    }
                }
            }
        }
    }
}

struct GaugeBar: View {
    let label: String
    let fraction: Double
    let tint: Color
    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(GameFont.font(.hud, size: 9))
                .foregroundColor(Color.white.opacity(0.85))
                .frame(width: 40, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.45))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(0, geo.size.width * CGFloat(fraction)))
                }
            }
            .frame(height: 8)
        }
    }
}

// MARK: - Touch controls

struct VirtualStick: View {
    @EnvironmentObject var model: GameViewModel
    @State private var knob: CGSize = .zero
    private let side: CGFloat = 150

    private var radius: CGFloat { side / 2 }

    /// True while the stick is pushed hard enough sideways, and level enough,
    /// that the pod's drill will bite the rock beside it instead of just
    /// flying along the tunnel. The stick turns amber to show the cut.
    private var sideCutActive: Bool {
        let limit = radius - 29
        let vector = CGVector(dx: knob.width / limit, dy: -knob.height / limit)
        return abs(vector.dx) >= Tuning.sideDrillPush
            && abs(vector.dy) < Tuning.sideDrillLevel
            && vector.dy >= -Tuning.sideDrillDown
    }

    var body: some View {
        let cutTint = Color(red: 1, green: 0.78, blue: 0.3)
        ZStack {
            Circle().fill(sideCutActive ? cutTint.opacity(0.16) : Color.white.opacity(0.08))
            Circle().strokeBorder(sideCutActive ? cutTint.opacity(0.85) : Color.white.opacity(0.25),
                                  lineWidth: 2)
            Circle()
                .fill(sideCutActive ? cutTint.opacity(0.75) : Color.white.opacity(0.38))
                .frame(width: 58, height: 58)
                .offset(knob)
        }
        .frame(width: side, height: side)
        .animation(.easeOut(duration: 0.12), value: sideCutActive)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    let dx = value.location.x - radius
                    let dy = value.location.y - radius
                    let length = hypot(dx, dy)
                    let limit = radius - 29
                    let scale = length > limit ? limit / length : 1
                    knob = CGSize(width: dx * scale, height: dy * scale)
                    var vector = CGVector(dx: knob.width / limit, dy: -knob.height / limit)
                    if hypot(vector.dx, vector.dy) < 0.12 {
                        vector = .zero
                    }
                    model.input.direction = vector
                }
                .onEnded { _ in
                    knob = .zero
                    model.input.direction = .zero
                }
        )
    }
}

struct ConsumableBar: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(ConsumableKind.allCases.prefix(3)) { kind in
                    consumableButton(kind)
                }
            }
            HStack(spacing: 8) {
                ForEach(ConsumableKind.allCases.dropFirst(3)) { kind in
                    consumableButton(kind)
                }
            }
        }
    }

    private func consumableButton(_ kind: ConsumableKind) -> some View {
        ConsumableButton(kind: kind, owned: model.count(kind)) {
            model.input.push(inputAction(for: kind))
        }
    }

    private func inputAction(for kind: ConsumableKind) -> InputState.Action {
        switch kind {
        case .dynamite: return .dynamite
        case .plasticExplosive: return .plasticExplosive
        case .reserveFuel: return .reserveFuel
        case .hullRepair: return .hullRepair
        case .teleporter: return .teleporter
        case .quantumTeleporter: return .quantumTeleporter
        }
    }
}

/// One HUD consumable button. An empty button is dimmed and inert. The
/// explosives and teleporters ask for a short hold, filling a small bar at the
/// bottom of the button, so a stray brush while steering cannot set one off;
/// the fuel and repair buttons still fire on a single tap.
private struct ConsumableButton: View {
    let kind: ConsumableKind
    let owned: Int
    let action: () -> Void

    /// How long the explosive and teleport buttons must be held to fire.
    private let holdDuration: Double = 0.45
    @State private var holdProgress: CGFloat = 0

    private var empty: Bool { owned <= 0 }

    private var holdsToFire: Bool {
        switch kind {
        case .dynamite, .plasticExplosive, .teleporter, .quantumTeleporter: return true
        case .reserveFuel, .hullRepair: return false
        }
    }

    var body: some View {
        if holdsToFire {
            face
                .onLongPressGesture(minimumDuration: holdDuration, maximumDistance: 30,
                                    pressing: { pressing in
                                        guard !empty else { return }
                                        if pressing {
                                            withAnimation(.linear(duration: holdDuration)) {
                                                holdProgress = 1
                                            }
                                        } else {
                                            withAnimation(.easeOut(duration: 0.12)) {
                                                holdProgress = 0
                                            }
                                        }
                                    }, perform: {
                                        guard !empty else { return }
                                        holdProgress = 0
                                        action()
                                    })
                .disabled(empty)
        } else {
            Button {
                action()
            } label: {
                face
            }
            .buttonStyle(.plain)
            .disabled(empty)
        }
    }

    private var face: some View {
        VStack(spacing: 2) {
            Image(systemName: kind.symbolName)
                .font(.system(size: 15, weight: .bold))
            Text(kind.shortLabel)
                .font(GameFont.font(.hud, size: 9))
            Text("\(owned)")
                .font(GameFont.font(.hud, size: 10, weight: .bold))
        }
        .foregroundColor(.white.opacity(empty ? 0.45 : 1))
        .frame(width: 60, height: 60)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(uiColor: kind.tint).opacity(empty ? 0.16 : 0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(empty ? 0.15 : (holdProgress > 0 ? 0.85 : 0.45)),
                              lineWidth: holdsToFire ? 1.5 : 0)
        )
        .overlay(alignment: .bottom) {
            if holdsToFire {
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(empty ? 0.08 : 0.18))
                    Capsule().fill(Color.white.opacity(0.9))
                        .frame(width: 40 * holdProgress)
                }
                .frame(width: 40, height: 3)
                .padding(.bottom, 6)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("\(kind.displayName), \(owned) left")
        .accessibilityHint(empty ? "None left" : (holdsToFire ? "Hold to use" : "Tap to use"))
    }
}

// MARK: - Menus and end-of-run cards

struct OverlayCard<Content: View>: View {
    private let content: Content
    /// The inventory, help and options screens spring and fade in like the
    /// shop panels; the end-of-run cards come up as they are.
    private let springsIn: Bool
    @State private var shown = false

    init(springsIn: Bool = false, @ViewBuilder content: () -> Content) {
        self.springsIn = springsIn
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .opacity(springsIn && !shown ? 0 : 1)
            VStack(spacing: 14) {
                content
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.12))
            )
            .padding(28)
            .scaleEffect(springsIn && !shown ? 0.9 : 1)
            .opacity(springsIn && !shown ? 0 : 1)
        }
        .onAppear {
            guard springsIn else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }
}

struct MenuView: View {
    @EnvironmentObject var model: GameViewModel

    private let green = Color(red: 0.42, green: 1.0, blue: 0.55)
    private let gold = Color(red: 0.98, green: 0.82, blue: 0.38)

    var body: some View {
        if let art = PixelArtFactory.bundledImage("home_art.jpg") {
            HomeArt(art: art)
        } else {
            drawn
        }
    }

    /// The home screen drawn in code, used when the home art is not in the
    /// bundle.
    private var drawn: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            ZStack {
                CaveBackdrop()

                VStack(spacing: 0) {
                    Spacer(minLength: height * 0.03)

                    // The MOTHERLOAD wordmark with the version badge and the
                    // iOS edition tag beneath it, as the home art shows them.
                    VStack(alignment: .trailing, spacing: 4) {
                        TitleWordmark("MOTHERLOAD", size: min(width * 0.135, 58))
                            .frame(maxWidth: .infinity)
                        HStack(spacing: 6) {
                            Spacer(minLength: 0)
                            Tag(text: version, colour: gold)
                            Tag(text: "iOS EDITION", colour: green)
                        }
                    }
                    .padding(.horizontal, width * 0.06)

                    if model.hasSavedGame {
                        VStack(spacing: 2) {
                            Text("BEST: \(Int(model.save.maxDepth).formatted()) FT · $\(model.save.totalEarned.formatted())")
                                .font(GameFont.font(.terminal, size: 11))
                                .foregroundColor(green.opacity(0.9))
                            RunLogRows(runs: model.save.recentRuns, green: green)
                        }
                        .padding(.top, 5)
                    }

                    Spacer(minLength: height * 0.015)

                    // The mining pod in the middle of the cave.
                    PodPortrait()
                        .frame(width: min(width * 0.60, 290),
                               height: min(width * 0.60, 290) * 0.82)
                        .frame(maxHeight: height * 0.30)

                    Spacer(minLength: height * 0.015)

                    // The metal menu panel with the four destinations.
                    VStack(spacing: 9) {
                        MenuButton("NEW GAME", lit: true,
                                   leading: "chevron.left.2",
                                   trailing: "chevron.right.2") {
                            model.showSlotPicker(.newGame)
                        }
                        MenuButton("LOAD GAME", lit: false,
                                   dimmed: !model.hasAnySavedGame,
                                   trailing: "square.and.arrow.down.fill") {
                            model.showSlotPicker(.load)
                        }
                        MenuButton("INSTRUCTIONS", lit: true,
                                   leading: "info.square.fill") {
                            model.showingHelp = true
                        }
                        MenuButton("OPTIONS & AUDIO", lit: false,
                                   leading: "gearshape.fill",
                                   trailing: "speaker.wave.2.fill") {
                            model.showingOptions = true
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(red: 0.15, green: 0.14, blue: 0.13))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color(red: 0.45, green: 0.38, blue: 0.27), lineWidth: 3)
                    )
                    .padding(.horizontal, width * 0.08)

                    Spacer(minLength: height * 0.02)

                    HStack(spacing: 10) {
                        FooterButton("CREDITS") {
                            model.flash("Motherload — a recreation of XGen Studios' mining game")
                        }
                        FooterButton("LEADERBOARDS") {
                            model.showLeaderboard()
                        }
                    }
                    .padding(.horizontal, width * 0.06)

                    VStack(spacing: 2) {
                        Text("XGEN STUDIOS")
                            .font(GameFont.font(.heading, size: 11))
                            .foregroundColor(Color(white: 0.52))
                        Text("© 2026 RECREATION")
                            .font(GameFont.font(.terminal, size: 9))
                            .foregroundColor(Color(white: 0.44))
                    }
                    .padding(.top, height * 0.018)
                    .padding(.bottom, height * 0.02)
                }
            }
            .frame(width: width, height: height)
        }
        .ignoresSafeArea()
    }

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1"
        return "v\(short)"
    }
}

/// The home screen photo: the gold MOTHERLOAD logo, the drill pod in its cave
/// and the metal menu panel, with tap areas over the buttons the picture
/// carries.
private struct HomeArt: View {
    let art: UIImage
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let artSize = art.size
            let scale = min(size.width / artSize.width, size.height / artSize.height)
            let drawnWidth = artSize.width * scale
            let drawnHeight = artSize.height * scale
            let originX = (size.width - drawnWidth) / 2
            let originY = (size.height - drawnHeight) / 2

            ZStack(alignment: .topLeading) {
                Color(red: 0.10, green: 0.07, blue: 0.05)
                    .frame(width: size.width, height: size.height)

                Image(uiImage: art)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: drawnWidth, height: drawnHeight)
                    .offset(x: originX, y: originY)

                // Tap areas over the buttons the picture carries, given in the
                // picture's own 1152x2048 pixels and fitted to the buttons as
                // the art draws them: the four menu plates down the middle and
                // the two short buttons in the bottom corners.
                zone(CGRect(x: 248, y: 1240, width: 656, height: 100),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.showSlotPicker(.newGame)
                }
                zone(CGRect(x: 248, y: 1380, width: 656, height: 100),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.showSlotPicker(.load)
                }
                zone(CGRect(x: 248, y: 1517, width: 656, height: 120),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.showingHelp = true
                }
                zone(CGRect(x: 248, y: 1650, width: 656, height: 125),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.showingOptions = true
                }
                zone(CGRect(x: 45, y: 1905, width: 240, height: 95),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.flash("Motherload — a recreation of XGen Studios' mining game")
                }
                zone(CGRect(x: 800, y: 1905, width: 310, height: 95),
                     scale: scale, origin: CGPoint(x: originX, y: originY)) {
                    model.showLeaderboard()
                }

                if model.hasSavedGame {
                    // The BEST line and the last runs sit on a small dark plate
                    // in the clear strip between the pod and the menu panel,
                    // fitted to the picture so they never cover the logo, the
                    // pod or any of the menu buttons.
                    RecordPlate(maxDepth: model.save.maxDepth,
                                totalEarned: model.save.totalEarned,
                                runs: model.save.recentRuns,
                                green: Color(red: 0.42, green: 1.0, blue: 0.55),
                                scale: scale)
                        .frame(width: min(712 * scale, size.width - 24))
                        .position(x: originX + 576 * scale,
                                  y: originY + 1050 * scale)
                }
            }
        }
        .ignoresSafeArea()
    }

    private func zone(_ rect: CGRect, scale: CGFloat, origin: CGPoint,
                      action: @escaping () -> Void) -> some View {
        Color.clear
            .frame(width: rect.width * scale, height: rect.height * scale)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .position(x: origin.x + rect.midX * scale, y: origin.y + rect.midY * scale)
    }
}

/// The title's BEST line and last runs on a small dark plate: it sits in the
/// strip of rock between the pod and the menu panel, staying with the picture
/// as it scales so it never covers the logo or a button. The text grows a
/// little on wider screens so it keeps the same weight as the art.
private struct RecordPlate: View {
    let maxDepth: Double
    let totalEarned: Int
    let runs: [RunRecord]
    let green: Color
    let scale: CGFloat

    private var labelSize: CGFloat { min(16, max(10, 10.5 * scale / 0.52)) }
    private var rowSize: CGFloat { max(8, labelSize * 0.82) }

    var body: some View {
        VStack(spacing: 1) {
            Text("BEST: \(Int(maxDepth).formatted()) FT · $\(totalEarned.formatted())")
                .font(GameFont.font(.terminal, size: labelSize))
                .foregroundColor(green.opacity(0.95))
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            RunLogRows(runs: runs, green: green, fontSize: rowSize)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(red: 0.06, green: 0.07, blue: 0.06).opacity(0.86))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(red: 0.45, green: 0.38, blue: 0.27).opacity(0.9), lineWidth: 1.5)
        )
    }
}

/// The last runs under the title's BEST line: small green rows, newest first,
/// each the deepest depth the run reached and what it earned. Hidden while the
/// log is empty.
private struct RunLogRows: View {
    let runs: [RunRecord]
    let green: Color
    var fontSize: CGFloat = 9

    var body: some View {
        if !runs.isEmpty {
            VStack(spacing: 2) {
                ForEach(Array(runs.enumerated()), id: \.offset) { _, run in
                    Text("\(Int(run.depth).formatted()) FT · $\(run.earned.formatted())")
                        .font(GameFont.font(.terminal, size: fontSize))
                        .foregroundColor(green.opacity(0.72))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
    }
}

/// The home art's gold lettering with its dark bronze drop shadow.
private struct TitleWordmark: View {
    let text: String
    let size: CGFloat

    init(_ text: String, size: CGFloat) {
        self.text = text
        self.size = size
    }

    var body: some View {
        ZStack {
            Text(text)
                .font(GameFont.font(.heading, size: size))
                .foregroundColor(Color(red: 0.20, green: 0.11, blue: 0.04))
                .offset(y: size * 0.07)
            Text(text)
                .font(GameFont.font(.heading, size: size))
                .foregroundStyle(
                    LinearGradient(colors: [Color(red: 1.0, green: 0.95, blue: 0.62),
                                            Color(red: 0.95, green: 0.76, blue: 0.26),
                                            Color(red: 0.66, green: 0.45, blue: 0.13)],
                                   startPoint: .top, endPoint: .bottom)
                )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.35)
    }
}

/// A small green-edged tag, as the version and edition plates on the home art.
private struct Tag: View {
    let text: String
    let colour: Color

    var body: some View {
        Text(text)
            .font(GameFont.font(.terminal, size: 11))
            .foregroundColor(colour)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color(red: 0.06, green: 0.13, blue: 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(colour.opacity(0.65), lineWidth: 1)
            )
    }
}

/// The mining pod over a warm lamp glow, in the middle of the cave.
private struct PodPortrait: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(red: 1.0, green: 0.72, blue: 0.28, opacity: 0.32),
                                              Color(red: 1.0, green: 0.62, blue: 0.2, opacity: 0)],
                                     center: .center, startRadius: 6, endRadius: 150))
            if let image = PixelArtFactory.bundledImage("pod_0") {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
            } else {
                Image(systemName: "airplane")
                    .font(.system(size: 76, weight: .black))
                    .foregroundColor(Color(red: 0.85, green: 0.65, blue: 0.25))
            }
        }
    }
}

/// A big metal-framed button on the home art's panel: green when lit and gold
/// otherwise, carrying the small icons the art shows beside its words.
private struct MenuButton: View {
    let title: String
    let lit: Bool
    var dimmed: Bool = false
    var leading: String? = nil
    var trailing: String? = nil
    let action: () -> Void

    init(_ title: String, lit: Bool, dimmed: Bool = false,
         leading: String? = nil, trailing: String? = nil,
         action: @escaping () -> Void) {
        self.title = title
        self.lit = lit
        self.dimmed = dimmed
        self.leading = leading
        self.trailing = trailing
        self.action = action
    }

    private var tint: Color {
        lit ? Color(red: 0.42, green: 1.0, blue: 0.55)
            : Color(red: 0.98, green: 0.82, blue: 0.38)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let leading {
                    Image(systemName: leading)
                        .font(.system(size: 17, weight: .bold))
                }
                Spacer(minLength: 0)
                Text(title)
                    .font(GameFont.font(.terminal, size: 21))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                if let trailing {
                    Image(systemName: trailing)
                        .font(.system(size: 17, weight: .bold))
                }
            }
            .foregroundColor(tint.opacity(dimmed ? 0.4 : 1))
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(lit
                        ? Color(red: 0.07, green: 0.20, blue: 0.11)
                        : Color(red: 0.16, green: 0.13, blue: 0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(tint.opacity(dimmed ? 0.3 : 0.75), lineWidth: 2)
            )
        }
        .buttonStyle(PressStyle())
        .disabled(dimmed)
    }
}

/// The two small buttons at the foot of the home art.
private struct FooterButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(GameFont.font(.terminal, size: 13))
                .foregroundColor(Color(white: 0.86))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(red: 0.17, green: 0.17, blue: 0.17))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(white: 0.4), lineWidth: 1.5)
                )
        }
        .buttonStyle(PressStyle())
    }
}

/// A button sinks and dims a touch while held, so picking a menu line reads.
private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// The rock cave behind the home art: brown stone, warm hanging lamps and a
/// few gem crystals glinting in its walls.
private struct CaveBackdrop: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Color(red: 0.16, green: 0.10, blue: 0.06),
                                        Color(red: 0.07, green: 0.05, blue: 0.03)],
                               startPoint: .top, endPoint: .bottom)
                ForEach(0..<7, id: \.self) { index in
                    let x = CGFloat(index) / 6
                    let y = CGFloat((index * 37) % 10) / 10
                    let colours: [Color] = [
                        Color(red: 0.2, green: 0.8, blue: 0.45),
                        Color(red: 0.95, green: 0.78, blue: 0.25),
                        Color(red: 0.35, green: 0.62, blue: 0.95),
                        Color(red: 0.9, green: 0.3, blue: 0.3),
                    ]
                    Diamond()
                        .fill(colours[index % colours.count].opacity(0.7))
                        .frame(width: 20 + CGFloat(index % 3) * 8,
                               height: 26 + CGFloat(index % 3) * 10)
                        .position(x: geo.size.width * (index % 2 == 0 ? 0.08 : 0.92),
                                  y: geo.size.height * (0.24 + y * 0.6))
                }
                ForEach([0.25, 0.75], id: \.self) { spot in
                    Circle()
                        .fill(RadialGradient(colors: [Color(red: 1.0, green: 0.85, blue: 0.55, opacity: 0.32),
                                                      Color(red: 1.0, green: 0.7, blue: 0.3, opacity: 0)],
                                             center: .center, startRadius: 2, endRadius: 110))
                        .frame(width: 220, height: 220)
                        .position(x: geo.size.width * spot, y: geo.size.height * 0.08)
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

struct GameOverView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard {
            if let art = PixelArtFactory.bundledImage("death_screen_0") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 220, maxHeight: 120)
            }
            Text("HULL BREACHED")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.red)
            RunSummary(depth: model.maxDepth,
                       earned: model.save.totalEarned,
                       cargo: model.lostCargoValue,
                       cargoLabel: "Cargo lost")
            Text("Your pod was torn open and everything in the cargo bay is lost. A rescue crew patched the hull and dropped you back on the surface.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(Color.white.opacity(0.85))
            Button("Return to Surface") {
                model.respawn(loseCargo: true)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}

struct VictoryView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard {
            if let art = PixelArtFactory.bundledImage("win_screen") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 300, maxHeight: 160)
            }
            Text("NATAS' GUARDIAN IS DOWN")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(.yellow)
                .multilineTextAlignment(.center)
            RunSummary(depth: model.maxDepth,
                       earned: model.save.totalEarned,
                       cargo: model.cargoValue(),
                       cargoLabel: "Cargo kept")
            Text("The deep hall is yours. A bounty of $\(Boss.bounty.formatted()) has been paid into your account.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(Color.white.opacity(0.85))
            Button("Back to Surface") {
                model.respawn(loseCargo: false)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}

/// The run's totals under an end-of-run card's heading: the deepest depth
/// reached, what the runs have earned and what became of the cargo in the
/// bay, as plain lines in the same style as the pause card's depth and money.
private struct RunSummary: View {
    let depth: Double
    let earned: Int
    let cargo: Int
    let cargoLabel: String

    var body: some View {
        VStack(spacing: 3) {
            Text("Deepest: \(Int(depth).formatted()) ft.")
                .foregroundColor(.white)
            Text("Earned: $\(earned.formatted())")
                .foregroundColor(.yellow)
            Text("\(cargoLabel): $\(cargo.formatted())")
                .foregroundColor(.white)
        }
        .font(GameFont.font(.hud, size: 13))
        .multilineTextAlignment(.center)
    }
}

// MARK: - Inventory, help and options

struct InventoryView: View {
    @EnvironmentObject var model: GameViewModel

    private struct CargoLine: Identifiable {
        let ore: OreKind
        let count: Int
        var id: String { ore.rawValue }
    }

    private var cargoLines: [CargoLine] {
        model.save.cargo.compactMap { key, count in
            guard let ore = OreKind(rawValue: key), count > 0 else { return nil }
            return CargoLine(ore: ore, count: count)
        }
        .sorted { $0.ore.value > $1.ore.value }
    }

    private func depthHint(for ore: OreKind) -> String {
        guard let band = MineWorld.oreDepthRange(ore) else {
            return "Not found in the mine"
        }
        return "\(Int(band.lowerBound).formatted())–\(Int(band.upperBound).formatted()) ft"
    }

    var body: some View {
        OverlayCard(springsIn: true) {
            HStack {
                Text("INVENTORY")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                Spacer()
                Button("CLOSE") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.showingInventory = false
                    }
                }
                .buttonStyle(.bordered)
            }
            if let art = PixelArtFactory.bundledImage("hud_inventory") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 54)
            }
            Text("Cargo bay · \(model.cargoWeight) of \(model.cargoCapacity)")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.white)
            if cargoLines.isEmpty {
                Text("The cargo bay is empty.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            ForEach(cargoLines) { line in
                HStack(spacing: 8) {
                    if let icon = PixelArtFactory.bundledImage("cargo_\(line.ore.rawValue)") {
                        Image(uiImage: icon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.ore.displayName)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(depthHint(for: line.ore))
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer()
                    Text("×\(line.count)")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                    Text("$\((line.ore.value * line.count).formatted())")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.yellow)
                }
            }
            Text("EQUIPMENT")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.green)
            ForEach(UpgradeCategory.allCases) { category in
                HStack(spacing: 8) {
                    let tier = model.tier(category)
                    if let picture = PixelArtFactory.bundledImage("upgrade_\(category.rawValue)_\(min(tier, category.maxTier))") {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 34, height: 34)
                    }
                    Text(category.name(forTier: tier))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text(category.formattedValue(tier: tier))
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
            Text("Items")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.green)
            ForEach(ConsumableKind.allCases) { item in
                HStack(spacing: 8) {
                    Image(systemName: item.symbolName)
                        .frame(width: 24)
                        .foregroundColor(Color(uiColor: item.tint))
                    Text(item.displayName)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text("×\(model.count(item))")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
        }
    }
}

struct HelpView: View {
    @EnvironmentObject var model: GameViewModel

    private struct Section: Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    /// The original's instructions list, worded for the touch stick and the
    /// HUD buttons this game uses instead of the original's keys.
    private static let sections: [Section] = [
        Section(title: "Control your pod",
                text: "Hold up on the stick to fly, and let go and the pod falls. Hold down to drill the ground beneath you, or hold left or right to cut sideways."),
        Section(title: "Trade minerals",
                text: "Fly over the Mineral Processor to sell your cargo, the Fuel Station to refuel, the Junk Shop to repair or buy items, and the Upgrade Shop to fit better parts."),
        Section(title: "Open Inventory",
                text: "Tap INV in the top right corner to see your cargo, your parts and the items you carry. HELP opens this screen; OPTIONS opens the analyzer to save the game and set the music and the sound."),
        Section(title: "Use Nanobots",
                text: "Tap REP and the hull repair nanobots patch up to 30 points of hull, anywhere you are."),
        Section(title: "Use Dynamite",
                text: "Hold DYN for a moment to set off a stick of dynamite: it clears a small pocket of rock, and the pod takes a knock if it is close."),
        Section(title: "Use Plastic Explosives",
                text: "Hold C4 for a moment to set off the plastic explosives: a much bigger blast that clears a wide area around the pod."),
        Section(title: "Use Quantum Teleporter",
                text: "Hold QTM for a moment and the teleporter sends the pod up somewhere above the surface. Where it lands is anyone's guess."),
        Section(title: "Use Matter Transmitter",
                text: "Hold MAT for a moment and the transmitter beams the pod straight back to the surface."),
    ]

    var body: some View {
        OverlayCard(springsIn: true) {
            Text("HOW TO MINE")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(.yellow)
            if let art = PixelArtFactory.bundledImage("hud_help") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 54)
            }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Self.sections) { section in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(section.title.uppercased())
                                .font(GameFont.font(.terminal, size: 12))
                                .foregroundColor(Color(red: 0.36, green: 0.95, blue: 0.40))
                            Text(section.text)
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 380)
            Button("Back") {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.showingHelp = false
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

/// The options card: the original's Quantum Particle State Analyzer 6000, a
/// dark green screen in a grey frame that asks about saving, with the mute
/// toggle, New Game and Back kept beneath the save section.
struct OptionsView: View {
    @EnvironmentObject var model: GameViewModel
    /// True once YES has written the save: the screen then shows the
    /// original's confirmation until OK closes the card.
    @State private var saved = false
    @State private var shown = false
    @State private var confirmingNewGame = false

    private let screenGreen = Color(red: 0.09, green: 0.24, blue: 0.13)
    private let textGreen = Color(red: 0.36, green: 0.95, blue: 0.40)

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Text("QUANTUM PARTICLE STATE ANALYZER 6000")
                    .font(GameFont.font(.terminal, size: 12, weight: .semibold))
                    .foregroundColor(textGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color(white: 0.42))

                VStack(spacing: 14) {
                    saveSection
                    Toggle(isOn: $model.isMusicMuted) {
                        Text("MUSIC")
                            .font(GameFont.font(.terminal, size: 13))
                            .foregroundColor(.white)
                    }
                    Slider(value: $model.musicVolume, in: 0...1)
                        .tint(textGreen)
                        .accessibilityLabel("Music volume")
                        .padding(.horizontal, 4)
                    Button("New Game") {
                        if model.hasSavedGame {
                            confirmingNewGame = true
                        } else {
                            withAnimation(.easeOut(duration: 0.18)) {
                                model.showingOptions = false
                            }
                            model.startNewGame()
                        }
                    }
                    .buttonStyle(.bordered)
                    Button("Back") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingOptions = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(screenGreen)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color(white: 0.42), lineWidth: 3)
            )
            .frame(maxWidth: 340)
            .padding(28)
            .scaleEffect(shown ? 1 : 0.9)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
        .alert("Start a New Game?", isPresented: $confirmingNewGame) {
            Button("Erase & Start", role: .destructive) {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.showingOptions = false
                }
                model.startNewGame()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The saved run in Slot \(model.activeSlot) will be erased.")
        }
    }

    /// The save section in the middle of the screen: the original asks
    /// whether to save, then confirms once YES has written the file.
    @ViewBuilder
    private var saveSection: some View {
        if saved {
            VStack(spacing: 12) {
                Text("Game Saved Successfully!")
                    .font(GameFont.font(.terminal, size: 17))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                greenButton("OK") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.showingOptions = false
                    }
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 8) {
                Text("Would you like to Save your game?")
                    .font(GameFont.font(.terminal, size: 14))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("(Saving will reset your current score)")
                    .font(GameFont.font(.terminal, size: 12, weight: .regular))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 16) {
                    greenButton("YES") {
                        model.saveProgress()
                        saved = true
                    }
                    greenButton("NO") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingOptions = false
                        }
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// One of the save screen's green buttons, in flat colour.
    private func greenButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(GameFont.font(.terminal, size: 15))
                .foregroundColor(textGreen)
                .frame(width: 72, height: 34)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(white: 0.06).opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(textGreen.opacity(0.85), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The pause card over the darkened mine when the player comes back to a run
/// they left: the same plain dark card as the options, the current depth and
/// money, and RESUME or BACK TO TITLE.
struct PauseView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard(springsIn: true) {
            Text("PAUSED")
                .font(GameFont.font(.heading, size: 18))
                .foregroundColor(.yellow)
            Text("\(Int(model.depth)) ft.")
                .font(GameFont.font(.hud, size: 15))
                .foregroundColor(.white)
            Text("$" + model.money.formatted())
                .font(GameFont.font(.hud, size: 15))
                .foregroundColor(.yellow)
            HStack(spacing: 12) {
                Button("RESUME") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.resumeRun()
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("BACK TO TITLE") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.leaveRun()
                    }
                }
                .buttonStyle(.bordered)
            }
        }
    }
}



/// The title screen's leaderboard card: the saved best run and the last
/// logged runs, ranked with their deepest depth and earnings, or a short line
/// when nothing has been recorded yet.
struct LeaderboardView: View {
    @EnvironmentObject var model: GameViewModel

    private let green = Color(red: 0.42, green: 1.0, blue: 0.55)

    /// The saved best run first, then the last logged runs as recorded.
    private var entries: [RunRecord] {
        var rows: [RunRecord] = []
        if model.hasSavedGame, model.save.maxDepth > 0 || model.save.totalEarned > 0 {
            rows.append(RunRecord(depth: model.save.maxDepth,
                                  earned: model.save.totalEarned))
        }
        rows.append(contentsOf: model.save.recentRuns)
        return rows
    }

    var body: some View {
        OverlayCard(springsIn: true) {
            Text("LEADERBOARDS")
                .font(GameFont.font(.heading, size: 18))
                .foregroundColor(.yellow)
            if entries.isEmpty {
                Text("No runs recorded yet")
                    .font(GameFont.font(.terminal, size: 14))
                    .foregroundColor(green)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 6) {
                    row(rank: "Rank", depth: "Depth", earned: "Earned")
                        .opacity(0.8)
                    Rectangle()
                        .fill(green.opacity(0.45))
                        .frame(height: 1)
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, run in
                        row(rank: "\(index + 1)",
                            depth: "\(Int(run.depth).formatted()) ft",
                            earned: "$\(run.earned.formatted())")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            Button("CLOSE") {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.showLeaderboard(false)
                }
            }
            .buttonStyle(.bordered)
        }
    }

    /// One flat row of the board: rank, deepest depth and what it earned.
    private func row(rank: String, depth: String, earned: String) -> some View {
        HStack(spacing: 8) {
            Text(rank)
                .frame(width: 46, alignment: .leading)
            Text(depth)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(earned)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(GameFont.font(.terminal, size: 13))
        .foregroundColor(green)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// The title's save-file card: the three save files, each with its best depth
/// and earnings, to load or to start a new game in. Starting a new game in a
/// file that already holds a run asks before erasing it.
struct SlotPickerView: View {
    let mode: SlotPickerMode
    @EnvironmentObject var model: GameViewModel
    @State private var slots: [SaveSlotSummary] = []
    @State private var pendingOverwrite: SaveSlotSummary? = nil

    private let green = Color(red: 0.42, green: 1.0, blue: 0.55)

    private var heading: String {
        mode == .newGame ? "NEW GAME" : "LOAD GAME"
    }

    var body: some View {
        OverlayCard(springsIn: true) {
            Text(heading)
                .font(GameFont.font(.heading, size: 18))
                .foregroundColor(.yellow)
            VStack(spacing: 8) {
                ForEach(slots) { slot in
                    slotRow(slot)
                }
            }
            .frame(maxWidth: .infinity)
            Button("CLOSE") {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.showSlotPicker(nil)
                }
            }
            .buttonStyle(.bordered)
        }
        .onAppear {
            slots = model.slotSummaries()
        }
        .alert(item: $pendingOverwrite) { slot in
            Alert(title: Text("Overwrite Slot \(slot.id)?"),
                  message: Text("The saved run in Slot \(slot.id) will be erased."),
                  primaryButton: .destructive(Text("Overwrite")) {
                      model.startNewGame(inSlot: slot.id)
                  },
                  secondaryButton: .cancel())
        }
    }

    /// One save file's row: its number, whether it is the file in use and its
    /// best run, or that it is empty.
    private func slotRow(_ slot: SaveSlotSummary) -> some View {
        Button {
            choose(slot)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("SLOT \(slot.id)")
                        .font(GameFont.font(.terminal, size: 14, weight: .semibold))
                        .foregroundColor(slot.hasSave ? green : Color(white: 0.62))
                    if slot.id == model.activeSlot {
                        Text("IN USE")
                            .font(GameFont.font(.terminal, size: 10))
                            .foregroundColor(.yellow)
                    }
                }
                Text(slot.hasSave
                     ? "BEST \(Int(slot.maxDepth).formatted()) FT · $\(slot.totalEarned.formatted())"
                     : "Empty")
                    .font(GameFont.font(.terminal, size: 11))
                    .foregroundColor(slot.hasSave ? green.opacity(0.8) : Color(white: 0.5))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.35))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke((slot.id == model.activeSlot ? Color.yellow : green).opacity(0.55),
                            lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(mode == .load && !slot.hasSave)
        .opacity(mode == .load && !slot.hasSave ? 0.55 : 1)
    }

    private func choose(_ slot: SaveSlotSummary) {
        switch mode {
        case .load:
            guard slot.hasSave else { return }
            model.loadGame(slot: slot.id)
        case .newGame:
            if slot.hasSave {
                pendingOverwrite = slot
            } else {
                model.startNewGame(inSlot: slot.id)
            }
        }
    }
}
